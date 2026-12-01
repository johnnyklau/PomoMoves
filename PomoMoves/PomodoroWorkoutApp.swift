import PomoCore
import SwiftData
import SwiftUI

/// How this process was launched, read once at startup.
enum LaunchMode {
    /// A real launch: on-disk store and the real system side effects.
    case normal
    /// PomoMovesTests run inside the app. Skip real startup (no on-disk
    /// store, no seeding, no cleanup, no UI) so hosted runs launch fast.
    case unitTestHost
    /// PomoMovesUITests pass `-ui-testing`. The real UI on a fresh in-memory
    /// library, so tests don't depend on what earlier runs left on the
    /// simulator, and inert side effects, so no real notifications or Live
    /// Activities are created.
    case uiTesting

    static let current: LaunchMode = {
        let process = ProcessInfo.processInfo
        if process.environment["XCTestConfigurationFilePath"] != nil { return .unitTestHost }
        if process.arguments.contains("-ui-testing") { return .uiTesting }
        return .normal
    }()
}

@main
struct PomodoroWorkoutApp: App {
    @State private var model =
        LaunchMode.current == .normal
        ? AppModel(
            notifications: NotificationScheduler(),
            liveActivity: ActivityKitLiveActivity(),
            haptics: UIKitHaptics()
        )
        : AppModel()
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        let schema = Schema([Exercise.self])
        if LaunchMode.current != .normal {
            return try! ModelContainer(
                for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
        do {
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)])
        } catch {
            // Falling back to an in-memory store trades persistence for not
            // crashing on launch if the on-disk store can't be opened
            // (e.g. an unmigratable schema change in a future update).
            return try! ModelContainer(
                for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
    }()

    init() {
        if LaunchMode.current == .normal {
            // Session state isn't persisted, so anything a previous session
            // left running is orphaned: its Live Activity and any end-of-phase
            // alert that would otherwise fire into an idle Home screen.
            LiveActivityManager.endLeftoverActivities()
            NotificationScheduler().cancelAll()
        }
    }

    var body: some Scene {
        WindowGroup {
            if LaunchMode.current == .unitTestHost {
                Color.clear
            } else {
                RootView()
                    .environment(model)
                    .preferredColorScheme(.dark)  // keeps the status bar legible on purple
                    // The UI uses fixed pixel-based sizing throughout by design;
                    // capping (rather than disabling) Dynamic Type keeps text
                    // legible for accessibility sizes without the hand-tuned
                    // layouts breaking at the largest system sizes.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                model.syncAfterForeground()
            }
        }
    }
}

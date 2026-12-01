import PomoCore
import SwiftData
import SwiftUI

/// Unit tests in PomoMovesTests run inside this app as their host. Skip
/// real startup there — no on-disk store, no seeding, no Live Activity
/// cleanup, no UI — so hosted test runs launch fast and leave no state.
/// (UI tests launch the app as a separate process, without this variable.)
private let isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

@main
struct PomodoroWorkoutApp: App {
    @State private var model = AppModel(
        notifications: NotificationScheduler(),
        liveActivity: ActivityKitLiveActivity(),
        haptics: UIKitHaptics()
    )
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        let schema = Schema([Exercise.self])
        if isUnitTestHost {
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
        if !isUnitTestHost {
            // Session state isn't persisted, so anything a previous session
            // left running is orphaned: its Live Activity and any end-of-phase
            // alert that would otherwise fire into an idle Home screen.
            LiveActivityManager.endLeftoverActivities()
            NotificationScheduler().cancelAll()
        }
    }

    var body: some Scene {
        WindowGroup {
            if isUnitTestHost {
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

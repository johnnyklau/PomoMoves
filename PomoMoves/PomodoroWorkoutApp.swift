import SwiftUI
import SwiftData

@main
struct PomodoroWorkoutApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer = {
        let schema = Schema([Exercise.self])
        do {
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)])
        } catch {
            // Falling back to an in-memory store trades persistence for not
            // crashing on launch if the on-disk store can't be opened
            // (e.g. an unmigratable schema change in a future update).
            return try! ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)   // keeps the status bar legible on purple
                // The UI uses fixed pixel-based sizing throughout by design;
                // capping (rather than disabling) Dynamic Type keeps text
                // legible for accessibility sizes without the hand-tuned
                // layouts breaking at the largest system sizes.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                model.syncAfterForeground()
            }
        }
    }
}

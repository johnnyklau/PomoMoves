import PomoCore
import SwiftData
import SwiftUI

/// Hosts Home (with Exercises/Insights reachable via top-right buttons) and
/// presents the running session as a full-screen cover on top.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context

    var body: some View {
        HomeView()
            .tint(Theme.gold)
            .fullScreenCover(
                isPresented: Binding(
                    get: { model.isSessionActive },
                    set: { if !$0 { model.endSession() } }
                )
            ) {
                SessionView()
                    .environment(model)
            }
            .task { seedLibraryIfNeeded() }
    }

    /// Populates the library with sample exercises on first launch only.
    private func seedLibraryIfNeeded() {
        // If the store can't be counted, don't guess "empty" — seeding a
        // library that already has exercises would duplicate the samples.
        guard let count = try? context.fetchCount(FetchDescriptor<Exercise>()), count == 0 else { return }
        for exercise in Exercise.makeSamples() {
            context.insert(exercise)
        }
        try? context.save()
    }
}

#Preview {
    RootView()
        .environment(AppModel())
        .modelContainer(for: Exercise.self, inMemory: true)
}

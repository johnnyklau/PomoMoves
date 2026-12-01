import PomoCore
import SwiftData
import SwiftUI

/// The exercise library and its "add exercise" entry point.
struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Exercise.title)]) private var exercises: [Exercise]
    @State private var showingAdd = false
    @State private var editingExercise: Exercise?
    @State private var pendingDeletion: Exercise?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Exercises")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Theme.text)
                            .kerning(-1)
                        Text("PomoMoves randomly chooses exercises you haven't done in a while.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.text(0.6))
                    }
                    .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(exercises.enumerated()), id: \.element.id) { index, ex in
                            Button {
                                editingExercise = ex
                            } label: {
                                ExerciseRow(exercise: ex)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                // At least one exercise must always remain —
                                // the break flow has no fallback UI for an
                                // empty library (AppModel.reveal(from:context:)
                                // just silently does nothing).
                                if exercises.count > 1 {
                                    Button(role: .destructive) {
                                        pendingDeletion = ex
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                            }
                            if index < exercises.count - 1 {
                                Divider().overlay(Theme.text(0.09))
                                    .padding(.leading, 76)
                            }
                        }
                    }
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
            }
            .purpleScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.onGold)
                            .frame(width: 34, height: 34)
                            .background(Theme.gold, in: Circle())
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddExerciseView()
            }
            .sheet(item: $editingExercise) { exercise in
                AddExerciseView(editing: exercise)
            }
            .confirmationDialog(
                "Delete this exercise?",
                isPresented: Binding(
                    get: { pendingDeletion != nil },
                    set: { if !$0 { pendingDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { delete(pendingDeletion) }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func delete(_ exercise: Exercise?) {
        guard let exercise, exercises.count > 1 else { return }
        if let videoFilename = exercise.videoFilename {
            MediaStore.deleteVideo(filename: videoFilename)
        }
        context.delete(exercise)
        try? context.save()
    }
}

private struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 14) {
            ExerciseMedia(exercise: exercise, cornerRadius: 12)
                .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(exercise.details)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text(0.55))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

#Preview {
    LibraryView()
        .modelContainer(for: Exercise.self, inMemory: true)
}

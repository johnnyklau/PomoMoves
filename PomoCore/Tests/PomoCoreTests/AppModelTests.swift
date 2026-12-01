import Testing
import Foundation
import SwiftData
@testable import PomoCore

@MainActor
struct AppModelTests {

    // MARK: Phase transitions

    @Test func startFocusEntersFocusPhaseWithFullDuration() {
        let model = AppModel()
        model.startFocus()
        #expect(model.phase == .focus)
        #expect(model.secondsRemaining == model.focusDuration)
        #expect(model.isPaused == false)
    }

    @Test func endSessionReturnsToIdleAndClearsExercise() {
        let model = AppModel()
        model.startFocus()
        model.currentExercise = Exercise(title: "Test", details: "")

        model.endSession()

        #expect(model.phase == .idle)
        #expect(model.currentExercise == nil)
        #expect(model.isSessionActive == false)
        #expect(model.secondsRemaining == model.focusDuration)
    }

    @Test func togglePauseFlipsIsPaused() {
        let model = AppModel()
        model.startFocus()

        model.togglePause()
        #expect(model.isPaused == true)

        model.togglePause()
        #expect(model.isPaused == false)
    }

    @Test func startNextFocusIncrementsCycleAndClearsExercise() {
        let model = AppModel()
        model.startFocus()
        model.currentExercise = Exercise(title: "Test", details: "")
        let startingCycle = model.cycle

        model.startNextFocus()

        #expect(model.cycle == startingCycle + 1)
        #expect(model.currentExercise == nil)
        #expect(model.phase == .focus)
    }

    // MARK: Weighted picker

    @Test func weightedPickerStronglyFavorsNeverShownExercise() {
        let now = Date()
        let neverShown = Exercise(title: "Never", details: "")
        let justShown = Exercise(title: "Just shown", details: "", lastShown: now)

        let picks = (0..<200).compactMap { _ in
            AppModel.weightedRandomExercise(from: [neverShown, justShown], excluding: nil, now: now)
        }
        let neverShownCount = picks.filter { $0.title == "Never" }.count

        // Weight ~120 vs weight ~1 — never-shown should dominate heavily.
        #expect(neverShownCount > 150)
    }

    @Test func weightedPickerDampensImmediateRepeat() {
        let now = Date()
        let a = Exercise(title: "A", details: "", lastShown: now.addingTimeInterval(-3600 * 10))
        let b = Exercise(title: "B", details: "", lastShown: now.addingTimeInterval(-3600 * 10))

        // Equally old, but `a` is the currently-shown exercise, so its
        // weight is damped ×0.1 relative to `b`.
        let picks = (0..<200).compactMap { _ in
            AppModel.weightedRandomExercise(from: [a, b], excluding: a.id, now: now)
        }
        let bCount = picks.filter { $0.title == "B" }.count

        #expect(bCount > 150)
    }

    @Test func nextBreakDampensThePreviousExercise() throws {
        let schema = Schema([Exercise.self])
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        let context = ModelContext(container)
        // Both shown "just now", so recency alone can't separate them.
        let a = Exercise(title: "A", details: "", lastShown: Date())
        let b = Exercise(title: "B", details: "", lastShown: Date())
        context.insert(a)
        context.insert(b)

        // Draw 0.2 each time. First break: weights ≈ [1, 1] → 0.4 lands on A.
        // Second break: A damped ×0.1 → weights ≈ [0.1, 1] → 0.22 lands on B.
        // (Undamped, the second draw would be 0.4 → A again.)
        let model = AppModel(randomUnit: { 0.2 })
        model.startFocus()
        model.reveal(from: [a, b], context: context)
        #expect(model.currentExercise === a)

        model.startNextFocus()
        model.reveal(from: [a, b], context: context)
        #expect(model.currentExercise === b)
    }

    @Test func previousExerciseCanBeDeletedBetweenBreaks() throws {
        let schema = Schema([Exercise.self])
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        let context = ModelContext(container)
        let a = Exercise(title: "A", details: "")
        let b = Exercise(title: "B", details: "")
        context.insert(a)
        context.insert(b)

        let model = AppModel(randomUnit: { 0 })
        model.startFocus()
        model.reveal(from: [a], context: context)
        model.startNextFocus()
        context.delete(a)
        try context.save()

        // Must not touch the deleted model while drawing the next one.
        model.reveal(from: [b], context: context)
        #expect(model.currentExercise === b)
    }

    @Test func liveActivityGetsEachRunningPhasesRealEndDate() throws {
        final class RecordingLiveActivity: LiveActivitySyncing {
            var calls: [(String, Date?)] = []
            func syncFocus(endDate: Date, isPaused: Bool) { calls.append(("focus", endDate)) }
            func syncBreak(endDate: Date, isPaused: Bool) { calls.append(("break", endDate)) }
            func syncReady() { calls.append(("ready", nil)) }
            func end() { calls.append(("end", nil)) }
        }
        let schema = Schema([Exercise.self])
        let context = ModelContext(try ModelContainer(
            for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        ))
        let exercise = Exercise(title: "A", details: "")
        context.insert(exercise)
        let live = RecordingLiveActivity()
        let model = AppModel(liveActivity: live)

        let focusStart = Date()
        model.startFocus()
        model.reveal(from: [exercise], context: context)
        model.endSession()

        #expect(live.calls.map(\.0) == ["focus", "break", "end"])
        let focusEnd = try #require(live.calls[0].1)
        let breakEnd = try #require(live.calls[1].1)
        #expect(abs(focusEnd.timeIntervalSince(focusStart) - 25 * 60) < 2)
        #expect(abs(breakEnd.timeIntervalSince(focusStart) - 5 * 60) < 2)
    }

    @Test func weightedPickerReturnsNilForEmptyLibrary() {
        #expect(AppModel.weightedRandomExercise(from: [], excluding: nil) == nil)
    }
}

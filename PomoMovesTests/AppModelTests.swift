import Testing
import Foundation
@testable import PomoWorkout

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
            AppModel.weightedRandomExercise(from: [a, b], excluding: a, now: now)
        }
        let bCount = picks.filter { $0.title == "B" }.count

        #expect(bCount > 150)
    }

    @Test func weightedPickerReturnsNilForEmptyLibrary() {
        #expect(AppModel.weightedRandomExercise(from: [], excluding: nil) == nil)
    }
}

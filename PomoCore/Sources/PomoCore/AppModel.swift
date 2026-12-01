import Foundation
import SwiftUI
import Observation
import SwiftData

/// Central app state: the session/timer and the weighted-random picker.
/// The exercise library itself lives in SwiftData — views read it via
/// `@Query`; `AppModel` only touches persistence in `reveal(from:context:)`,
/// the one place it needs to mark an exercise as shown. iOS 17+ (@Observable).
@Observable
final class AppModel {

    // MARK: Session phases
    enum Phase: Equatable {
        case idle       // on Home, nothing running
        case focus      // 25:00 counting down
        case ready      // time's up, waiting for the user to tap "I'm ready"
        case breakRest  // exercise revealed, 5:00 rest counting down (then free rest)
    }

    // MARK: Config
    let focusDuration = 25 * 60
    let breakDuration = 5 * 60

    // MARK: Session state
    var phase: Phase = .idle
    var secondsRemaining: Int = 25 * 60
    var isPaused = false
    var cycle = 1
    var currentExercise: Exercise?

    /// Target end time for the running phase — timing is derived from this
    /// rather than a manually-decremented counter, so it stays accurate
    /// across backgrounding.
    private var phaseEndDate: Date?
    private var timer: Timer?

    // MARK: Derived
    var isSessionActive: Bool { phase != .idle }

    var totalForPhase: Int {
        phase == .breakRest ? breakDuration : focusDuration
    }

    /// 0…1 elapsed progress for the current phase.
    var progress: Double {
        guard totalForPhase > 0 else { return 0 }
        return 1 - Double(secondsRemaining) / Double(totalForPhase)
    }

    var timeString: String {
        let s = max(0, secondsRemaining)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: Focus flow
    func startFocus() {
        // Cancel any still-pending break notification — startFocus() can now
        // be triggered early (skip-ahead button) before the break naturally ends.
        NotificationScheduler.cancel(.breakRest)
        phase = .focus
        secondsRemaining = focusDuration
        isPaused = false
        let end = Date().addingTimeInterval(TimeInterval(focusDuration))
        phaseEndDate = end
        startTimer()
        NotificationScheduler.requestAuthorizationIfNeeded()
        NotificationScheduler.scheduleEnd(.focus, at: end)
        syncLiveActivity()
    }

    func startNextFocus() {
        cycle += 1
        currentExercise = nil
        startFocus()
    }

    func endSession() {
        stopTimer()
        phase = .idle
        currentExercise = nil
        secondsRemaining = focusDuration
        phaseEndDate = nil
        cycle = 1
        NotificationScheduler.cancelAll()
        syncLiveActivity()
    }

    func togglePause() {
        isPaused.toggle()
        if isPaused {
            NotificationScheduler.cancel(phase)
        } else {
            let end = Date().addingTimeInterval(TimeInterval(secondsRemaining))
            phaseEndDate = end
            NotificationScheduler.scheduleEnd(phase, at: end)
        }
        syncLiveActivity()
    }

    // MARK: Break flow
    /// Called from the "I'm ready" button (or the focus "skip ahead" button,
    /// which calls this early) — draws the exercise, marks it shown in
    /// SwiftData, and starts the rest countdown.
    func reveal(from exercises: [Exercise], context: ModelContext) {
        // Cancel any still-pending focus notification — this can now fire
        // before focus naturally ends (skip-ahead button during .focus).
        NotificationScheduler.cancel(.focus)
        guard let picked = Self.weightedRandomExercise(from: exercises, excluding: currentExercise) else { return }
        picked.lastShown = Date()
        try? context.save()
        currentExercise = picked

        phase = .breakRest
        secondsRemaining = breakDuration
        isPaused = false
        let end = Date().addingTimeInterval(TimeInterval(breakDuration))
        phaseEndDate = end
        startTimer()
        NotificationScheduler.scheduleEnd(.breakRest, at: end)
        syncLiveActivity()
    }

    /// Mirrors the current phase/end-date/pause state onto the Lock Screen
    /// + Dynamic Island Live Activity.
    private func syncLiveActivity() {
        switch phase {
        case .focus:
            LiveActivityManager.syncFocus(endDate: phaseEndDate ?? Date(), isPaused: isPaused)
        case .breakRest:
            LiveActivityManager.syncBreak(endDate: phaseEndDate ?? Date(), isPaused: isPaused)
        case .ready:
            LiveActivityManager.syncReady()
        case .idle:
            LiveActivityManager.end()
        }
    }

    // MARK: Timer
    private func startTimer() {
        stopTimer()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        // `.common` (not the default `.default` run loop mode) so the
        // countdown keeps ticking while the run loop is in a tracking mode,
        // e.g. while the user is dragging a scroll view elsewhere on screen.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard !isPaused, let end = phaseEndDate else { return }

        secondsRemaining = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))

        if secondsRemaining == 0 {
            switch phase {
            case .focus:
                // Work finished — surface the "ready" alert and wait for the user.
                stopTimer()
                phase = .ready
                NotificationScheduler.cancel(.focus)
                Haptics.success()
                syncLiveActivity()
            case .breakRest:
                // Rest countdown done — free rest from here; stop ticking.
                stopTimer()
                NotificationScheduler.cancel(.breakRest)
                Haptics.light()
                syncLiveActivity()
            default:
                break
            }
        }
    }

    /// Recomputes timing from `phaseEndDate` when the app returns to the
    /// foreground — catches phase transitions that were missed while
    /// backgrounded (the visual `Timer` doesn't fire while suspended).
    func syncAfterForeground() {
        guard let end = phaseEndDate, phase == .focus || phase == .breakRest else { return }
        guard !isPaused else { return }

        let remaining = Int(end.timeIntervalSinceNow.rounded(.up))
        if remaining > 0 {
            secondsRemaining = remaining
            startTimer()
        } else {
            secondsRemaining = 0
            switch phase {
            case .focus:
                stopTimer()
                phase = .ready
                NotificationScheduler.cancel(.focus)
                syncLiveActivity()
            case .breakRest:
                stopTimer()
                NotificationScheduler.cancel(.breakRest)
                syncLiveActivity()
            default:
                break
            }
        }
    }

    // MARK: Weighted random
    /// Picks an exercise favouring ones that haven't appeared in a while.
    /// Never-shown exercises get a strong bias; the most recent pick is damped.
    /// A pure function (no persistence dependency) so it's trivially testable.
    static func weightedRandomExercise(
        from exercises: [Exercise],
        excluding current: Exercise?,
        now: Date = Date()
    ) -> Exercise? {
        guard !exercises.isEmpty else { return nil }

        let weights: [Double] = exercises.map { ex in
            var w: Double
            if let last = ex.lastShown {
                let hours = max(0, now.timeIntervalSince(last) / 3600)
                w = 1 + hours                      // older = heavier
            } else {
                w = 120                            // never shown = strong bias
            }
            if ex.id == current?.id { w *= 0.1 }   // avoid immediate repeat
            return w
        }

        let total = weights.reduce(0, +)
        guard total > 0 else { return exercises.randomElement() }

        var r = Double.random(in: 0..<total)
        for (i, w) in weights.enumerated() {
            if r < w { return exercises[i] }
            r -= w
        }
        return exercises.last
    }
}

/// Tiny haptics helper.
enum Haptics {
    static func success() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
    static func light() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}

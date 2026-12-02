import ActivityKit
import Foundation
import PomoCore

/// Starts/updates/ends the Lock Screen + Dynamic Island Live Activity that
/// mirrors the running focus/break countdown — analogous to the system
/// Clock app's timer. Only ever one Activity is live at a time; `sync`
/// starts it on first use and updates it in place afterwards so the system
/// treats it as one continuous session rather than flashing a new one.
enum LiveActivityManager {
    private static var currentActivity: Activity<PomoTimerAttributes>?

    static func syncFocus(endDate: Date, isPaused: Bool = false) {
        sync(phaseLabel: "Focus", endDate: endDate, isPaused: isPaused)
    }

    static func syncBreak(endDate: Date, isPaused: Bool = false) {
        sync(phaseLabel: "Break", endDate: endDate, isPaused: isPaused)
    }

    static func syncReady() {
        sync(phaseLabel: "Ready", endDate: Date(), isPaused: false)
    }

    /// Session state isn't persisted, so any Activity still alive at launch
    /// was left behind by a killed session — its frozen countdown would
    /// otherwise linger on the Lock Screen for hours, and a second Activity
    /// would appear beside it on the next Start.
    static func endLeftoverActivities() {
        for activity in Activity<PomoTimerAttributes>.activities where activity.id != currentActivity?.id {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    static func end() {
        guard let activity = currentActivity else { return }
        currentActivity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private static func sync(phaseLabel: String, endDate: Date, isPaused: Bool) {
        let state = PomoTimerAttributes.ContentState(endDate: endDate, phaseLabel: phaseLabel, isPaused: isPaused)
        // Stale at the end of a running countdown, so the system redraws the
        // widget then; otherwise it sits on "0:00" until the app next updates.
        let runningCountdown = !isPaused && phaseLabel != "Ready"
        let content = ActivityContent(state: state, staleDate: runningCountdown ? endDate : nil)

        if let currentActivity {
            Task { await currentActivity.update(content) }
        } else {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            currentActivity = try? Activity.request(attributes: PomoTimerAttributes(), content: content, pushType: nil)
        }
    }
}

/// `AppModel`'s window onto the Live Activity (it lives in PomoCore, which
/// can't see ActivityKit).
struct ActivityKitLiveActivity: LiveActivitySyncing {
    func syncFocus(endDate: Date, isPaused: Bool) {
        LiveActivityManager.syncFocus(endDate: endDate, isPaused: isPaused)
    }
    func syncBreak(endDate: Date, isPaused: Bool) {
        LiveActivityManager.syncBreak(endDate: endDate, isPaused: isPaused)
    }
    func syncReady() { LiveActivityManager.syncReady() }
    func end() { LiveActivityManager.end() }
}

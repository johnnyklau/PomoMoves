import ActivityKit
import Foundation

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

    static func end() {
        guard let activity = currentActivity else { return }
        currentActivity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    private static func sync(phaseLabel: String, endDate: Date, isPaused: Bool) {
        let state = PomoTimerAttributes.ContentState(endDate: endDate, phaseLabel: phaseLabel, isPaused: isPaused)
        let content = ActivityContent(state: state, staleDate: nil)

        if let currentActivity {
            Task { await currentActivity.update(content) }
        } else {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            currentActivity = try? Activity.request(attributes: PomoTimerAttributes(), content: content, pushType: nil)
        }
    }
}

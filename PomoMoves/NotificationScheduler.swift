import Foundation
import UserNotifications

/// Thin wrapper over `UNUserNotificationCenter` so a focus/break countdown
/// still alerts the user if the app is backgrounded when it ends.
enum NotificationScheduler {
    private static func identifier(for phase: AppModel.Phase) -> String? {
        switch phase {
        case .focus:     return "focus-end"
        case .breakRest: return "break-end"
        case .idle, .ready: return nil
        }
    }

    /// Requests notification permission the first time it's needed —
    /// called from `startFocus()` so the prompt appears when the user
    /// engages with the feature, not at cold launch.
    static func requestAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    static func scheduleEnd(_ phase: AppModel.Phase, at date: Date) {
        guard let id = identifier(for: phase) else { return }

        let content = UNMutableNotificationContent()
        switch phase {
        case .focus:
            content.title = "Time's up"
            content.body = "Nice work — tap to reveal your break move."
        case .breakRest:
            content.title = "Break's over"
            content.body = "Ready for your next focus round?"
        case .idle, .ready:
            return
        }
        content.sound = .default

        let interval = max(1, date.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.add(request)
    }

    static func cancel(_ phase: AppModel.Phase) {
        guard let id = identifier(for: phase) else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    static func cancelAll() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["focus-end", "break-end"])
    }
}

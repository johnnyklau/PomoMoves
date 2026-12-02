import Foundation
import UserNotifications

/// The slice of `UNUserNotificationCenter` the scheduler uses — a seam so
/// tests can drive the permission prompt.
public protocol NotificationCenterClient: AnyObject {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAlertAuthorization() async -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: NotificationCenterClient {
    public func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }

    public func requestAlertAuthorization() async -> Bool {
        (try? await requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

/// Never authorized, so nothing is ever scheduled — the default for
/// previews and tests. (`UNUserNotificationCenter.current()` crashes in a
/// process without an app bundle, such as `swift test`.)
public final class DisabledNotificationCenter: NotificationCenterClient {
    public init() {}
    public func authorizationStatus() async -> UNAuthorizationStatus { .denied }
    public func requestAlertAuthorization() async -> Bool { false }
    public func add(_ request: UNNotificationRequest) async throws {}
    public func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {}
}

/// Schedules the end-of-phase alert so a focus/break countdown still
/// notifies the user if the app is backgrounded when it ends.
///
/// Scheduling waits for notification permission: on first use the system
/// prompt is still on screen when the session starts, and a request added
/// before permission is granted is silently dropped by iOS.
public final class NotificationScheduler {
    private let center: NotificationCenterClient
    /// Bumped on every schedule/cancel per identifier, so a schedule still
    /// waiting on the permission prompt can't land after a later cancel.
    private var generations: [String: Int] = [:]
    private var pendingAuthorization: Task<Bool, Never>?

    public init(center: NotificationCenterClient = UNUserNotificationCenter.current()) {
        self.center = center
    }

    private static func identifier(for phase: AppModel.Phase) -> String? {
        switch phase {
        case .focus:     return "focus-end"
        case .breakRest: return "break-end"
        case .idle, .ready: return nil
        }
    }

    @discardableResult
    public func scheduleEnd(_ phase: AppModel.Phase, at date: Date) -> Task<Void, Never> {
        guard let id = Self.identifier(for: phase) else { return Task {} }
        let generation = bump(id)
        // Drop any earlier request now, even if we end up not re-adding one
        // (e.g. permission since revoked) — it would fire at a stale time.
        center.removePendingNotificationRequests(withIdentifiers: [id])

        return Task {
            guard await isAuthorized(), generations[id] == generation else { return }

            let content = UNMutableNotificationContent()
            switch phase {
            case .focus:
                content.title = "Time's up"
                content.body = "Nice work — tap to reveal your break move."
            case .breakRest:
                // The timed rest is over, but free rest continues until the
                // user starts the next round (matches the Live Activity).
                content.title = "Rest time's up"
                content.body = "Start your next focus whenever you're ready."
            case .idle, .ready:
                return
            }
            content.sound = .default

            // Measured now, not when scheduling began — the user may have
            // spent a while on the permission prompt.
            let interval = max(1, date.timeIntervalSinceNow)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    public func cancel(_ phase: AppModel.Phase) {
        guard let id = Self.identifier(for: phase) else { return }
        bump(id)
        center.removePendingNotificationRequests(withIdentifiers: [id])
    }

    public func cancelAll() {
        cancel(.focus)
        cancel(.breakRest)
    }

    @discardableResult
    private func bump(_ id: String) -> Int {
        let next = (generations[id] ?? 0) + 1
        generations[id] = next
        return next
    }

    /// Shares one in-flight prompt between concurrent schedules.
    private func isAuthorized() async -> Bool {
        switch await center.authorizationStatus() {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            if let pendingAuthorization { return await pendingAuthorization.value }
            let request = Task { await center.requestAlertAuthorization() }
            pendingAuthorization = request
            let granted = await request.value
            pendingAuthorization = nil
            return granted
        default:
            return false
        }
    }
}

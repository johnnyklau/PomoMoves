import Testing
import Foundation
import UserNotifications
@testable import PomoCore

/// Records calls in order; the permission prompt stays "on screen" until
/// the test answers it, like the real system alert.
@MainActor
final class FakeNotificationCenter: NotificationCenterClient {
    var status: UNAuthorizationStatus
    private(set) var events: [String] = []
    private var promptAnswer: CheckedContinuation<Bool, Never>?

    init(status: UNAuthorizationStatus) { self.status = status }

    func authorizationStatus() async -> UNAuthorizationStatus { status }

    func requestAlertAuthorization() async -> Bool {
        events.append("prompt")
        return await withCheckedContinuation { promptAnswer = $0 }
    }

    func add(_ request: UNNotificationRequest) async throws {
        events.append("add:\(request.identifier)")
    }

    func removePendingNotificationRequests(withIdentifiers ids: [String]) {
        events.append(contentsOf: ids.map { "remove:\($0)" })
    }

    var isPromptShowing: Bool { promptAnswer != nil }

    func answerPrompt(granted: Bool) {
        status = granted ? .authorized : .denied
        promptAnswer?.resume(returning: granted)
        promptAnswer = nil
    }
}

@MainActor
struct NotificationSchedulerTests {

    private func waitForPrompt(_ center: FakeNotificationCenter) async {
        while !center.isPromptShowing { await Task.yield() }
    }

    @Test func firstNotificationIsAddedOnlyAfterPermissionIsGranted() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        let scheduler = NotificationScheduler(center: center)

        let scheduling = scheduler.scheduleEnd(.focus, at: Date().addingTimeInterval(60))
        await waitForPrompt(center)
        #expect(!center.events.contains("add:focus-end"))

        center.answerPrompt(granted: true)
        await scheduling.value

        #expect(center.events.last == "add:focus-end")
    }

    @Test func nothingIsAddedWhenPermissionIsDenied() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        let scheduler = NotificationScheduler(center: center)

        let scheduling = scheduler.scheduleEnd(.focus, at: Date().addingTimeInterval(60))
        await waitForPrompt(center)
        center.answerPrompt(granted: false)
        await scheduling.value

        #expect(!center.events.contains("add:focus-end"))
    }

    @Test func cancellingWhileThePromptIsShowingWins() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        let scheduler = NotificationScheduler(center: center)

        let scheduling = scheduler.scheduleEnd(.focus, at: Date().addingTimeInterval(60))
        await waitForPrompt(center)
        scheduler.cancel(.focus)          // e.g. user ended the session
        center.answerPrompt(granted: true)
        await scheduling.value

        #expect(!center.events.contains("add:focus-end"))
    }

    @Test func alreadyAuthorizedSchedulesWithoutPrompting() async {
        let center = FakeNotificationCenter(status: .authorized)
        let scheduler = NotificationScheduler(center: center)

        await scheduler.scheduleEnd(.breakRest, at: Date().addingTimeInterval(60)).value

        #expect(!center.events.contains("prompt"))
        #expect(center.events.last == "add:break-end")
    }

    @Test func reschedulingClearsTheOldRequestEvenWithoutPermission() async {
        let center = FakeNotificationCenter(status: .denied)
        let scheduler = NotificationScheduler(center: center)

        await scheduler.scheduleEnd(.focus, at: Date().addingTimeInterval(60)).value

        // A request queued back when permission was granted must not
        // survive with its old end time.
        #expect(center.events == ["remove:focus-end"])
    }
}

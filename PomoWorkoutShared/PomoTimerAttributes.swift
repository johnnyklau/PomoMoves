import ActivityKit
import Foundation

/// Shared between the app and the widget extension — compiled into both
/// targets directly (see project.pbxproj) rather than via the app's
/// synchronized source folder, since ActivityKit requires the exact same
/// type on both sides of the Live Activity.
///
/// `nonisolated` because both targets default to MainActor isolation, and
/// ActivityKit uses this conformance off the main actor.
nonisolated struct PomoTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        /// "Focus", "Break", or "Ready" — a plain string so the widget
        /// extension doesn't need to depend on AppModel.Phase.
        var phaseLabel: String
        var isPaused: Bool
    }
}

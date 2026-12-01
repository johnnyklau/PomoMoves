import Foundation

/// Mirrors the running phase onto the Lock Screen / Dynamic Island.
/// The app's ActivityKit adapter implements this; ActivityKit doesn't
/// exist on macOS, where the core tests run.
public protocol LiveActivitySyncing {
    func syncFocus(endDate: Date, isPaused: Bool)
    func syncBreak(endDate: Date, isPaused: Bool)
    func syncReady()
    func end()
}

public protocol HapticsPlaying {
    func success()
    func light()
}

public struct NoLiveActivity: LiveActivitySyncing {
    public init() {}
    public func syncFocus(endDate: Date, isPaused: Bool) {}
    public func syncBreak(endDate: Date, isPaused: Bool) {}
    public func syncReady() {}
    public func end() {}
}

public struct NoHaptics: HapticsPlaying {
    public init() {}
    public func success() {}
    public func light() {}
}

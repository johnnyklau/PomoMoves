import Foundation
import SwiftData

/// A single exercise the user can be given during a break.
/// Media is optional — text-only exercises are allowed. `imageData` doubles
/// as the still photo, or an auto-generated poster frame when the media is
/// a video (`videoFilename` set); the video file itself lives in
/// `Documents/Videos/`, not in the store, via the app's `MediaStore`.
@Model
public final class Exercise {
    @Attribute(.unique) public var id: UUID = UUID()
    public var title: String
    public var details: String
    @Attribute(.externalStorage) public var imageData: Data?
    public var videoFilename: String?
    /// When this exercise was last drawn — drives the weighted picker.
    public var lastShown: Date?

    public init(
        title: String,
        details: String,
        imageData: Data? = nil,
        videoFilename: String? = nil,
        lastShown: Date? = nil
    ) {
        self.title = title
        self.details = details
        self.imageData = imageData
        self.videoFilename = videoFilename
        self.lastShown = lastShown
    }

    public var hasImage: Bool { imageData != nil }
    public var mediaIsVideo: Bool { videoFilename != nil }
}

extension Exercise {
    /// Fresh instances for first-launch seeding. Not a `static let` —
    /// `@Model` instances are reference types, and the same object can't be
    /// inserted into more than one `ModelContext` (previews, tests, app).
    public static func makeSamples() -> [Exercise] {
        [
            Exercise(title: "One-leg Stands", details: "Stay on one leg, then switch."),
            Exercise(title: "Squats", details: "Bodyweight, feet shoulder-width. Squat down and up, chest tall."),
            Exercise(
                title: "Wall Sit",
                details: "Back flat against the wall, thighs parallel to the floor. Hold and breathe."),
            Exercise(title: "Step Ups", details: "Grab a small step and go up & down."),
            Exercise(title: "Calf Raises", details: "Rise onto your toes, then lower under control."),
        ]
    }
}

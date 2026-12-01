import AVFoundation
import Foundation
import PomoCore
import UIKit

/// File-based storage for exercise demo videos. Videos are too large to
/// store as SwiftData blobs, so only the filename is persisted on
/// `Exercise` — the file itself lives under `Documents/Videos/`.
///
/// `nonisolated`: these are pure file-path/IO helpers with no shared
/// mutable state, so they shouldn't inherit the project's default
/// MainActor isolation — `Exercise.videoURL` needs to call `url(for:)`
/// synchronously from a nonisolated context.
nonisolated enum MediaStore {
    static var videosDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = documents.appendingPathComponent("Videos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// Copies a video from a (possibly temporary) source URL into permanent
    /// app storage and returns the filename to persist on the `Exercise`.
    static func saveVideo(from sourceURL: URL) throws -> String {
        let filename = "\(UUID().uuidString).\(sourceURL.pathExtension.isEmpty ? "mov" : sourceURL.pathExtension)"
        let destination = videosDirectory.appendingPathComponent(filename)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destination)
        return filename
    }

    static func url(for filename: String) -> URL {
        videosDirectory.appendingPathComponent(filename)
    }

    static func deleteVideo(filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
    }

    /// Generates a JPEG poster frame from the start of a video, used as the
    /// exercise's `imageData` thumbnail wherever a static image is needed.
    static func posterFrame(for videoURL: URL) async throws -> Data {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let cgImage = try await generator.image(at: .zero).image
        guard let data = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.85) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }
}

extension Exercise {
    /// Where this exercise's video file lives, if it has one.
    var videoURL: URL? { videoFilename.map(MediaStore.url(for:)) }
}

/// `ExerciseSaver`'s view of video storage.
struct MediaStoreFiles: MediaFiles {
    func importVideo(from source: URL) throws -> String { try MediaStore.saveVideo(from: source) }
    func deleteVideo(named filename: String) { MediaStore.deleteVideo(filename: filename) }
    func posterFrame(forVideoNamed filename: String) async -> Data? {
        try? await MediaStore.posterFrame(for: MediaStore.url(for: filename))
    }
    func deleteTemporaryFile(at url: URL) { try? FileManager.default.removeItem(at: url) }
}

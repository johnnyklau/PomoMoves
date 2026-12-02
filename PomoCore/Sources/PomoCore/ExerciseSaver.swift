import Foundation
import SwiftData

/// Video file storage, as `ExerciseSaver` needs it. The app's `MediaStore`
/// implements it; tests use a fake.
public protocol MediaFiles {
    /// Copies a picked/captured video into permanent storage; returns its filename.
    func importVideo(from source: URL) throws -> String
    func deleteVideo(named filename: String)
    func posterFrame(forVideoNamed filename: String) async -> Data?
    func deleteTemporaryFile(at url: URL)
}

/// Commits the add/edit-exercise form: imports media, writes the exercise,
/// and only then removes files it replaced — so a failed save never loses
/// the user's existing video.
public struct ExerciseSaver {
    public enum SaveError: Error, Equatable {
        case emptyTitle
        case videoImportFailed
        case persistFailed
    }

    private let files: MediaFiles

    public init(files: MediaFiles) {
        self.files = files
    }

    /// Whether the form's Save button should be enabled.
    public static func canSave(title: String) -> Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// - Parameter persist: writes the context; defaults to `context.save()`.
    public func save(
        title: String,
        details: String,
        media: MediaSelection,
        editing: Exercise?,
        into context: ModelContext,
        persist: (() throws -> Void)? = nil
    ) async throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw SaveError.emptyTitle }

        let decision = media.resolve()
        var imageData = decision.imageData
        var importedFilename: String?
        let videoFilename: String?

        switch decision.video {
        case .none:
            videoFilename = nil
        case .keep(let filename):
            videoFilename = filename
        case .importNew(let source):
            do {
                importedFilename = try files.importVideo(from: source)
            } catch {
                throw SaveError.videoImportFailed
            }
            videoFilename = importedFilename
            if imageData == nil, let importedFilename {
                // Save tapped before the async poster frame arrived.
                imageData = await files.posterFrame(forVideoNamed: importedFilename)
            }
        }

        // SwiftData's rollback() doesn't revert an edited model's in-memory
        // fields, so they're restored by hand if the write fails.
        let original = editing.map { ($0.title, $0.details, $0.imageData, $0.videoFilename) }

        if let editing {
            editing.title = title
            editing.details = details
            editing.imageData = imageData
            editing.videoFilename = videoFilename
        } else {
            context.insert(Exercise(title: title, details: details, imageData: imageData, videoFilename: videoFilename))
        }

        do {
            try (persist ?? { try context.save() })()
        } catch {
            if let editing, let original {
                (editing.title, editing.details, editing.imageData, editing.videoFilename) = original
            }
            // Then discard the pending change set (incl. an insert), so no
            // later autosave writes a half-reverted state.
            context.rollback()
            if let importedFilename { files.deleteVideo(named: importedFilename) }
            throw SaveError.persistFailed
        }

        if let old = decision.videoFilenameToDelete {
            files.deleteVideo(named: old)
        }
        // Kept until now so a failed save can be retried with the same picks.
        for url in media.temporaryFiles {
            files.deleteTemporaryFile(at: url)
        }
    }
}

import Foundation

/// What the add/edit-exercise form has chosen as media, and what saving it
/// should do. The source of truth is what the user actually picked — not
/// the Photo/Video segment, which only filters the picker.
public nonisolated struct MediaSelection {
    public enum Video: Equatable {
        case none
        case keep(String)      // existing file in MediaStore, unchanged
        case importNew(URL)    // freshly picked/captured, copy into MediaStore
    }

    public struct SaveDecision: Equatable {
        public var video: Video
        /// Photo, or the video's poster frame. `nil` with `.importNew` means
        /// the poster hadn't loaded yet — generate it at save time.
        public var imageData: Data?
        public var videoFilenameToDelete: String?
    }

    private let existingVideoFilename: String?
    private var keepsExistingVideo: Bool
    public private(set) var pendingVideoURL: URL?
    /// Every temporary video the user picked, including replaced ones —
    /// all of them should be deleted once the form is saved or cancelled.
    public private(set) var temporaryFiles: [URL] = []
    /// Shown in the preview: a photo, or a video's poster frame.
    public private(set) var imageData: Data?

    public init(existingImageData: Data? = nil, existingVideoFilename: String? = nil) {
        self.existingVideoFilename = existingVideoFilename
        self.keepsExistingVideo = existingVideoFilename != nil
        self.imageData = existingImageData
    }

    public var isVideo: Bool { pendingVideoURL != nil || keepsExistingVideo }
    public var hasMedia: Bool { isVideo || imageData != nil }

    public mutating func pickVideo(at url: URL) {
        pendingVideoURL = url
        temporaryFiles.append(url)
        keepsExistingVideo = false
        imageData = nil
    }

    public mutating func pickPhoto(_ data: Data) {
        pendingVideoURL = nil
        keepsExistingVideo = false
        imageData = data
    }

    /// Poster frames load asynchronously; drop one that arrives after the
    /// user has already moved on to different media.
    public mutating func setPoster(_ data: Data, for url: URL) {
        guard url == pendingVideoURL else { return }
        imageData = data
    }

    public mutating func remove() {
        pendingVideoURL = nil
        keepsExistingVideo = false
        imageData = nil
    }

    public func resolve() -> SaveDecision {
        let video: Video
        if let pendingVideoURL {
            video = .importNew(pendingVideoURL)
        } else if keepsExistingVideo, let existingVideoFilename {
            video = .keep(existingVideoFilename)
        } else {
            video = .none
        }
        let replacedExisting = existingVideoFilename != nil && video != .keep(existingVideoFilename!)
        return SaveDecision(
            video: video,
            imageData: imageData,
            videoFilenameToDelete: replacedExisting ? existingVideoFilename : nil
        )
    }
}

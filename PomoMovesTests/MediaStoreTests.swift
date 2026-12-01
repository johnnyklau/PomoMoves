import Foundation
import Testing

@testable import PomoMoves

/// The thin iOS-hosted layer: only code that needs the app sandbox lives
/// here. Logic tests belong in PomoCore (`swift test`) — see docs/testing.md.
struct MediaStoreTests {

    @Test func savedVideoIsCopiedIntoAppStorageAndCanBeDeleted() throws {
        let source = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        try Data([0x00, 0x01]).write(to: source)

        let filename = try MediaStore.saveVideo(from: source)
        let stored = MediaStore.url(for: filename)

        #expect(filename.hasSuffix(".mov"))
        #expect(FileManager.default.contents(atPath: stored.path) == Data([0x00, 0x01]))

        MediaStore.deleteVideo(filename: filename)
        #expect(!FileManager.default.fileExists(atPath: stored.path))
    }
}

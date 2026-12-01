import Testing
import Foundation
@testable import PomoCore

struct MediaSelectionTests {

    private let videoURL = URL(fileURLWithPath: "/tmp/picked.mov")
    private let poster = Data([0x01])

    @Test func pickedVideoIsImportedEvenBeforeItsPosterLoads() {
        var selection = MediaSelection()
        selection.pickVideo(at: videoURL)

        // Save tapped immediately — no poster frame yet.
        let decision = selection.resolve()

        #expect(decision.video == .importNew(videoURL))
        #expect(decision.videoFilenameToDelete == nil)
    }

    @Test func editingWithoutChangesKeepsTheExistingVideo() {
        let selection = MediaSelection(existingImageData: poster, existingVideoFilename: "old.mov")

        let decision = selection.resolve()

        #expect(decision.video == .keep("old.mov"))
        #expect(decision.imageData == poster)
        #expect(decision.videoFilenameToDelete == nil)
    }

    @Test func pickingAPhotoReplacesAndDeletesTheExistingVideo() {
        var selection = MediaSelection(existingImageData: poster, existingVideoFilename: "old.mov")
        let photo = Data([0x02])

        selection.pickPhoto(photo)
        let decision = selection.resolve()

        #expect(decision.video == .none)
        #expect(decision.imageData == photo)
        #expect(decision.videoFilenameToDelete == "old.mov")
    }

    @Test func removingMediaClearsEverythingAndDeletesTheExistingVideo() {
        var selection = MediaSelection(existingImageData: poster, existingVideoFilename: "old.mov")

        selection.remove()
        let decision = selection.resolve()

        #expect(decision.video == .none)
        #expect(decision.imageData == nil)
        #expect(decision.videoFilenameToDelete == "old.mov")
    }

    @Test func aLatePosterForAReplacedVideoIsIgnored() {
        var selection = MediaSelection()
        let photo = Data([0x02])

        selection.pickVideo(at: videoURL)
        selection.pickPhoto(photo)
        selection.setPoster(poster, for: videoURL)   // async poster arrives late

        let decision = selection.resolve()
        #expect(decision.video == .none)
        #expect(decision.imageData == photo)
    }
}

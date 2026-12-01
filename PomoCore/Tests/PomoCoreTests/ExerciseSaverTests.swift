import Testing
import Foundation
import SwiftData
@testable import PomoCore

/// Records file operations; import can be made to fail.
final class FakeMediaFiles: MediaFiles {
    private(set) var events: [String] = []
    private var imports = 0

    func importVideo(from source: URL) throws -> String {
        imports += 1
        let name = "imported-\(imports).mov"
        events.append("import:\(source.lastPathComponent)->\(name)")
        return name
    }
    func deleteVideo(named filename: String) { events.append("deleteVideo:\(filename)") }
    func posterFrame(forVideoNamed filename: String) async -> Data? { Data([0xAA]) }
    func deleteTemporaryFile(at url: URL) { events.append("deleteTemp:\(url.lastPathComponent)") }
}

struct PersistFailed: Error {}

@MainActor
struct ExerciseSaverTests {
    private func makeContext() throws -> ModelContext {
        let schema = Schema([Exercise.self])
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        return ModelContext(container)
    }

    @Test func failedSaveKeepsTheOldVideoAndDropsTheNewImport() async throws {
        let context = try makeContext()
        let existing = Exercise(title: "Squats", details: "", imageData: Data([1]), videoFilename: "old.mov")
        context.insert(existing)
        try context.save()

        let files = FakeMediaFiles()
        var media = MediaSelection(existingImageData: Data([1]), existingVideoFilename: "old.mov")
        media.pickVideo(at: URL(fileURLWithPath: "/tmp/new.mov"))

        await #expect(throws: ExerciseSaver.SaveError.persistFailed) {
            try await ExerciseSaver(files: files).save(
                title: "Squats", details: "", media: media,
                editing: existing, into: context,
                persist: { throw PersistFailed() }
            )
        }

        #expect(!files.events.contains("deleteVideo:old.mov"))
        #expect(files.events.contains("deleteVideo:imported-1.mov"))
        #expect(existing.videoFilename == "old.mov")
        // Nothing half-reverted left pending for a later (auto)save to write.
        #expect(!context.hasChanges)
    }

    @Test func successfulSaveRemovesReplacedVideoAndAllTemporaryPicks() async throws {
        let context = try makeContext()
        let existing = Exercise(title: "Squats", details: "", imageData: Data([1]), videoFilename: "old.mov")
        context.insert(existing)
        try context.save()

        let files = FakeMediaFiles()
        var media = MediaSelection(existingImageData: Data([1]), existingVideoFilename: "old.mov")
        media.pickVideo(at: URL(fileURLWithPath: "/tmp/first.mov"))   // replaced below
        media.pickVideo(at: URL(fileURLWithPath: "/tmp/second.mov"))

        try await ExerciseSaver(files: files).save(
            title: "Squats", details: "", media: media, editing: existing, into: context
        )

        #expect(existing.videoFilename == "imported-1.mov")
        #expect(files.events.contains("deleteVideo:old.mov"))
        #expect(files.events.contains("deleteTemp:first.mov"))
        #expect(files.events.contains("deleteTemp:second.mov"))
    }

    @Test func savedTextIsTrimmed() async throws {
        let context = try makeContext()

        try await ExerciseSaver(files: FakeMediaFiles()).save(
            title: "  Wall Sit \n", details: "\nHold it.  ", media: MediaSelection(),
            editing: nil, into: context
        )

        let saved = try context.fetch(FetchDescriptor<Exercise>())
        #expect(saved.map(\.title) == ["Wall Sit"])
        #expect(saved.map(\.details) == ["Hold it."])
    }

    @Test func blankTitleIsRejectedBeforeTouchingAnything() async throws {
        let context = try makeContext()
        let files = FakeMediaFiles()
        var media = MediaSelection()
        media.pickVideo(at: URL(fileURLWithPath: "/tmp/new.mov"))

        await #expect(throws: ExerciseSaver.SaveError.emptyTitle) {
            try await ExerciseSaver(files: files).save(
                title: "   ", details: "", media: media, editing: nil, into: context
            )
        }

        #expect(files.events.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
        #expect(!ExerciseSaver.canSave(title: " \n "))
        #expect(ExerciseSaver.canSave(title: " Squats "))
    }

    @Test func failedSaveOfANewExerciseLeavesNothingBehind() async throws {
        let context = try makeContext()

        await #expect(throws: ExerciseSaver.SaveError.persistFailed) {
            try await ExerciseSaver(files: FakeMediaFiles()).save(
                title: "Lunges", details: "", media: MediaSelection(),
                editing: nil, into: context, persist: { throw PersistFailed() }
            )
        }

        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
    }
}

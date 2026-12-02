import Foundation
import SwiftData
import Testing

@testable import PomoCore

@MainActor
struct PersistenceTests {

    private func makeInMemoryContext() throws -> ModelContext {
        let schema = Schema([Exercise.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }

    @Test func insertAndFetchRoundTrip() throws {
        let context = try makeInMemoryContext()
        let exercise = Exercise(title: "Squats", details: "Bodyweight squats")
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())

        #expect(fetched.count == 1)
        #expect(fetched.first?.title == "Squats")
        #expect(fetched.first?.details == "Bodyweight squats")
    }

    @Test func mutatingLastShownPersistsAcrossFetch() throws {
        let context = try makeInMemoryContext()
        let exercise = Exercise(title: "Wall Sit", details: "Hold it")
        context.insert(exercise)
        try context.save()

        let now = Date()
        exercise.lastShown = now
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.first?.lastShown?.timeIntervalSince1970.rounded() == now.timeIntervalSince1970.rounded())
    }

    /// Shipped stores (v1.0.x) were created when `Exercise` lived in the app
    /// module. SwiftData maps rows by entity name, so it must stay
    /// "Exercise" (not module-qualified) or existing libraries won't load.
    @Test func storeEntityKeepsItsShippedName() {
        let schema = Schema([Exercise.self])
        #expect(schema.entities.map(\.name) == ["Exercise"])
        #expect(
            Set(schema.entities.first?.attributes.map(\.name) ?? []) == [
                "id", "title", "details", "imageData", "videoFilename", "lastShown",
            ])
    }
}

import Testing
import Foundation
import SwiftData
@testable import PictureVault

typealias Tag = PictureVault.Tag

@MainActor
struct PictureVaultTests {

    private let controller: PersistenceController
    private var ctx: ModelContext { controller.container.mainContext }

    init() throws {
        controller = try PersistenceController(inMemory: true)
    }

    private func makeImage(id: UUID = UUID(), name: String = "a.jpg") -> ArchivedImage {
        ArchivedImage(
            id: id,
            originalStorageKey: "Originals/\(name)",
            originalFileName: name,
            fileExtension: "jpg"
        )
    }

    // Create and fetch
    @Test func createAndFetchImage() throws {
        let id = UUID()
        ctx.insert(makeImage(id: id, name: "test.jpg"))
        try ctx.save()

        let all = try ctx.fetch(FetchDescriptor<ArchivedImage>())
        #expect(all.count == 1)
        #expect(all.first?.id == id)
        #expect(all.first?.originalFileName == "test.jpg")
        #expect(all.first?.originalStorageKey == "Originals/test.jpg")
    }

    // Update notes
    @Test func updateNotes() throws {
        let image = makeImage()
        ctx.insert(image)
        try ctx.save()

        image.notes = "My note"
        try ctx.save()

        let fetched = try ctx.fetch(FetchDescriptor<ArchivedImage>())
        #expect(fetched.first?.notes == "My note")
    }

    // Tag link works in both directions
    @Test func tagLinkBothDirections() throws {
        let image = makeImage()
        let tag = try Tag(name: "Food")
        ctx.insert(image)
        ctx.insert(tag)

        image.assignTag(tag, origin: .user)
        try ctx.save()

        #expect(image.tags.count == 1)
        #expect(image.tags.first?.id == tag.id)
        #expect(tag.images.count == 1)
        #expect(tag.images.first?.id == image.id)
    }

    // Deleting an image keeps the tag
    @Test func deletingImageKeepsTag() throws {
        let image = makeImage()
        let tag = try Tag(name: "Receipt")
        ctx.insert(image)
        ctx.insert(tag)
        image.assignTag(tag, origin: .user)
        try ctx.save()

        ctx.delete(image)
        try ctx.save()

        let tags = try ctx.fetch(FetchDescriptor<Tag>())
        let images = try ctx.fetch(FetchDescriptor<ArchivedImage>())
        #expect(tags.count == 1)
        #expect(images.isEmpty)
    }

    // Deleting a tag keeps the image
    @Test func deletingTagKeepsImage() throws {
        let image = makeImage()
        let tag = try Tag(name: "Receipt")
        ctx.insert(image)
        ctx.insert(tag)
        image.assignTag(tag, origin: .user)
        try ctx.save()

        ctx.delete(tag)
        try ctx.save()

        let images = try ctx.fetch(FetchDescriptor<ArchivedImage>())
        #expect(images.count == 1)
        #expect(images.first?.tags.isEmpty == true)
    }

    // Data survives reopening the store
    @Test func dataSurvivesReopen() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("store")
        defer { try? FileManager.default.removeItem(at: url) }

        let id = UUID()
        do {
            let first = try PersistenceController(storeURL: url)
            first.container.mainContext.insert(makeImage(id: id))
            try first.container.mainContext.save()
        }

        let second = try PersistenceController(storeURL: url)
        let all = try second.container.mainContext.fetch(
            FetchDescriptor<ArchivedImage>()
        )
        #expect(all.count == 1)
        #expect(all.first?.id == id)
    }

    // AI cannot re-add a tag the user removed
    @Test func aiCannotReAddTagRemovedByUser() throws {
        let image = makeImage()
        let tag = try Tag(name: "Food")
        ctx.insert(image)
        ctx.insert(tag)

        image.assignTag(tag, origin: .ai)
        image.removeTagAsUser(tag)
        image.assignTag(tag, origin: .ai)   // AI retry

        #expect(image.tags.isEmpty)
    }

    // The user can add a removed tag again
    @Test func userCanReAddRemovedTag() throws {
        let image = makeImage()
        let tag = try Tag(name: "Food")
        ctx.insert(image)
        ctx.insert(tag)

        image.assignTag(tag, origin: .ai)
        image.removeTagAsUser(tag)
        image.assignTag(tag, origin: .user)

        #expect(image.tags.count == 1)
    }

    @Test func tagNamesAreTrimmedAndCannotBeEmpty() throws {
        let tag = try Tag(name: "  Food  ")
        #expect(tag.name == "Food")

        #expect(throws: TagValidationError.emptyName) {
            try Tag(name: " \n\t ")
        }
    }

    // A failing container is reported as a typed error, not a crash
    @Test func containerFailureIsThrownAsPersistenceError() {
        struct SimulatedFailure: Error {}

        #expect(throws: PersistenceError.self) {
            _ = try PersistenceController(inMemory: true) { _, _ in
                throw SimulatedFailure()
            }
        }
    }
}

import Foundation
import SwiftData
import Testing
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import PictureVault

@MainActor
struct ImageRepositoryTests {

    // MARK: - Test Environment

    private func withRepository(
        _ body: (
            ImageRepository,
            ModelContext
        ) async throws -> Void
    ) async throws {

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "ImageRepositoryTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let controller = PersistenceController(
            inMemory: true
        )

        let context = ModelContext(controller.container)
        context.autosaveEnabled = false

        let storage = try LocalImageStorageService(
            rootDirectory: directory
        )

        let repository = ImageRepository(
            modelContext: context,
            storageService: storage
        )

        try await body(repository, context)
    }

    private func makeImage(
        name: String
    ) -> ArchivedImage {

        let id = UUID()

        return ArchivedImage(
            id: id,
            originalStorageKey: "Originals/\(id.uuidString).jpg",
            originalFileName: name,
            fileExtension: "jpg"
        )
    }

    // MARK: - Fetch Tests

    @Test
    func fetchAllReturnsOnlyActiveImages() async throws {

        try await withRepository { repository, context in

            let activeImage = makeImage(name: "active.jpg")

            let pendingImage = makeImage(name: "pending.jpg")
            pendingImage.vaultState = .pendingDeletion

            context.insert(activeImage)
            context.insert(pendingImage)

            try context.save()

            let images = try await repository.fetchAll()

            #expect(images.count == 1)
            #expect(images.first?.id == activeImage.id)
        }
    }

    @Test
    func fetchImageReturnsMatchingImage() async throws {

        try await withRepository { repository, context in

            let image = makeImage(name: "receipt.jpg")

            context.insert(image)
            try context.save()

            let fetchedImage = try await repository.fetchImage(
                id: image.id
            )

            #expect(fetchedImage?.id == image.id)

            let missingImage = try await repository.fetchImage(
                id: UUID()
            )

            #expect(missingImage == nil)
        }
    }

    // MARK: - Update Tests

    @Test
    func updateNotesSavesNewValue() async throws {

        try await withRepository { repository, context in

            let image = makeImage(name: "receipt.jpg")
            let imageID = image.id

            context.insert(image)
            try context.save()

            try await repository.updateNotes(
                imageID: imageID,
                notes: "Updated receipt"
            )

            let verificationContext = ModelContext(
                context.container
            )

            let descriptor = FetchDescriptor<ArchivedImage>(
                predicate: #Predicate<ArchivedImage> {
                    $0.id == imageID
                }
            )

            let fetchedImage = try #require(
                verificationContext.fetch(descriptor).first
            )

            #expect(fetchedImage.notes == "Updated receipt")
        }
    }
    // helper function
    
    private func makeImportFixture(
        named name: String,
        in directory: URL,
        red: CGFloat = 0.2
    ) throws -> URL {

        let url = directory.appendingPathComponent(name)

        let context = try #require(
            CGContext(
                data: nil,
                width: 120,
                height: 90,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        )

        context.setFillColor(
            red: red,
            green: 0.4,
            blue: 0.8,
            alpha: 1.0
        )

        context.fill(
            CGRect(
                x: 0,
                y: 0,
                width: 120,
                height: 90
            )
        )

        let image = try #require(context.makeImage())

        let destination = try #require(
            CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        )

        CGImageDestinationAddImage(
            destination,
            image,
            nil
        )

        try #require(
            CGImageDestinationFinalize(destination)
        )

        return url
    }

    private func makeImportRequest(
        url: URL,
        sourceType: ImageSourceType = .other,
        sourceIdentifier: String? = nil
    ) -> ImageImportRequest {

        ImageImportRequest(
            sourceURL: url,
            sourceType: sourceType,
            sourceIdentifier: sourceIdentifier,
            originalFileName: url.lastPathComponent,
            capturedAt: nil
        )
    }

    private func makeImportTestDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "ImportTests-\(UUID().uuidString)",
                isDirectory: true
            )

        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        return directory
    }
    
    @Test
        func importImageCreatesArchivedImage() async throws {

            let directory = try makeImportTestDirectory()

            defer {
                try? FileManager.default.removeItem(at: directory)
            }

            let url = try makeImportFixture(
                named: "receipt.png",
                in: directory
            )

            try await withRepository { repository, context in

                let request = makeImportRequest(url: url)

                let result = try await repository.importImage(request)

                switch result {
                case .imported(let image):

                    #expect(image.originalFileName == "receipt.png")
                    #expect(image.pixelWidth == 120)
                    #expect(image.pixelHeight == 90)
                    #expect(image.contentType == UTType.png.identifier)
                    #expect(image.fileSizeBytes > 0)
                    #expect(image.contentSHA256?.count == 64)
                    #expect(image.thumbnailStorageKey != nil)
                    #expect(image.vaultState == .active)

                case .alreadyPresent:
                    Issue.record("Expected a newly imported image.")
                }

                let images = try await repository.fetchAll()

                #expect(images.count == 1)
            }
        }
    
    @Test
    func duplicateSourceIdentifierReturnsExistingImage() async throws {

        let directory = try makeImportTestDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let firstURL = try makeImportFixture(
            named: "first.png",
            in: directory,
            red: 0.2
        )

        let secondURL = try makeImportFixture(
            named: "second.png",
            in: directory,
            red: 0.8
        )

        try await withRepository { repository, context in

            let firstRequest = makeImportRequest(
                url: firstURL,
                sourceType: .photos,
                sourceIdentifier: "PHOTO-001"
            )

            let secondRequest = makeImportRequest(
                url: secondURL,
                sourceType: .photos,
                sourceIdentifier: "PHOTO-001"
            )

            let firstResult = try await repository.importImage(
                firstRequest
            )

            guard case .imported(let original) = firstResult else {
                Issue.record("Expected first import to succeed.")
                return
            }

            let secondResult = try await repository.importImage(
                secondRequest
            )

            guard case .alreadyPresent(let existing) = secondResult else {
                Issue.record("Expected source identifier duplicate.")
                return
            }

            #expect(existing.id == original.id)

            let images = try await repository.fetchAll()

            #expect(images.count == 1)
        }
    }
    
    @Test
    func duplicateContentPreservesUserNotes() async throws {

        let directory = try makeImportTestDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let firstURL = try makeImportFixture(
            named: "original.png",
            in: directory
        )

        let secondURL = directory
            .appendingPathComponent("copy.png")

        try FileManager.default.copyItem(
            at: firstURL,
            to: secondURL
        )

        try await withRepository { repository, context in

            let firstRequest = makeImportRequest(
                url: firstURL,
                sourceType: .photos,
                sourceIdentifier: "PHOTO-001"
            )

            let secondRequest = makeImportRequest(
                url: secondURL,
                sourceType: .drive,
                sourceIdentifier: "DRIVE-001"
            )

            let firstResult = try await repository.importImage(
                firstRequest
            )

            guard case .imported(let original) = firstResult else {
                Issue.record("Expected first import to succeed.")
                return
            }

            try await repository.updateNotes(
                imageID: original.id,
                notes: "My original receipt"
            )

            let secondResult = try await repository.importImage(
                secondRequest
            )

            guard case .alreadyPresent(let existing) = secondResult else {
                Issue.record("Expected content hash duplicate.")
                return
            }

            #expect(existing.id == original.id)
            #expect(existing.notes == "My original receipt")
            #expect(existing.sourceType == .photos)
            #expect(existing.sourceIdentifier == "PHOTO-001")

            let images = try await repository.fetchAll()

            #expect(images.count == 1)
        }
    }

    @Test
    func sameIdentifierFromDifferentSourcesIsNotDuplicate() async throws {

        let directory = try makeImportTestDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let firstURL = try makeImportFixture(
            named: "photos.png",
            in: directory,
            red: 0.2
        )

        let secondURL = try makeImportFixture(
            named: "drive.png",
            in: directory,
            red: 0.8
        )

        try await withRepository { repository, context in

            let firstRequest = makeImportRequest(
                url: firstURL,
                sourceType: .photos,
                sourceIdentifier: "SAME-ID"
            )

            let secondRequest = makeImportRequest(
                url: secondURL,
                sourceType: .drive,
                sourceIdentifier: "SAME-ID"
            )

            let first = try await repository.importImage(
                firstRequest
            )

            let second = try await repository.importImage(
                secondRequest
            )

            guard case .imported(let firstImage) = first,
                  case .imported(let secondImage) = second else {
                Issue.record("Expected two distinct images.")
                return
            }

            #expect(firstImage.id != secondImage.id)

            let images = try await repository.fetchAll()

            #expect(images.count == 2)
        }
    }

    @Test
    func concurrentImportsCreateOnlyOneImage() async throws {

        let directory = try makeImportTestDirectory()

        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let url = try makeImportFixture(
            named: "concurrent.png",
            in: directory
        )

        try await withRepository { repository, context in

            let request = makeImportRequest(url: url)

            let firstTask = Task { @MainActor in
                let result = try await repository.importImage(
                    request
                )

                switch result {
                case .imported(let image):
                    return (image.id, true)

                case .alreadyPresent(let image):
                    return (image.id, false)
                }
            }

            let secondTask = Task { @MainActor in
                let result = try await repository.importImage(
                    request
                )

                switch result {
                case .imported(let image):
                    return (image.id, true)

                case .alreadyPresent(let image):
                    return (image.id, false)
                }
            }

            let first = await firstTask.result
            let second = await secondTask.result

            let firstResult = try first.get()
            let secondResult = try second.get()

            #expect(firstResult.0 == secondResult.0)
            #expect(firstResult.1 != secondResult.1)

            let images = try await repository.fetchAll()

            #expect(images.count == 1)
        }
    }


}

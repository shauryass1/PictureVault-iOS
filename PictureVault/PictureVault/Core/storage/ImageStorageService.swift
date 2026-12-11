import Foundation
import ImageIO
import UniformTypeIdentifiers

 

public protocol ImageStorageService: Sendable {

    func storeOriginal(
        from sourceURL: URL,
        imageID: UUID
    ) async throws -> StoredImageFile

    func createThumbnail(
        for originalKey: String,
        imageID: UUID
    ) async throws -> StoredImageFile

    func url(
        for storageKey: String
    ) throws -> URL

    func deleteFiles(
        for imageID: UUID
    ) async throws
}


 

public actor LocalImageStorageService: ImageStorageService {

    private enum Directory: String {
        case originals = "Originals"
        case thumbnails = "Thumbnails"
    }

    //private let  FileManager.default:  FileManager.default
    private let rootDirectory: URL

    private let maximumThumbnailPixelSize: Int
    private let jpegQuality: CGFloat

    public init(
        rootDirectory: URL? = nil,
        maximumThumbnailPixelSize: Int = 512,
        jpegQuality: CGFloat = 0.82
    ) throws {

        guard maximumThumbnailPixelSize > 0,
              (0...1).contains(jpegQuality) else {
            throw ImageStorageError.destinationUnavailable
        }

        self.maximumThumbnailPixelSize = maximumThumbnailPixelSize
        self.jpegQuality = jpegQuality

        if let rootDirectory {
            self.rootDirectory = rootDirectory.standardizedFileURL
        } else {
            guard let applicationSupport =  FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first else {
                throw ImageStorageError.destinationUnavailable
            }

            self.rootDirectory = applicationSupport
                .appendingPathComponent("PictureVault", isDirectory: true)
        }

        try LocalImageStorageService.createDirectories(at: self.rootDirectory)
    }


     

    private static func createDirectories(
        at rootDirectory: URL
    ) throws {

        do {
            for directory in ["Originals", "Thumbnails"] {

                let directoryURL = rootDirectory
                    .appendingPathComponent(
                        directory,
                        isDirectory: true
                    )

                try  FileManager.default.createDirectory(
                    at: directoryURL,
                    withIntermediateDirectories: true
                )
            }

        } catch {
            throw ImageStorageError.fileWriteFailed(
                underlying: error
            )
        }
    }


     

    public func storeOriginal(
        from sourceURL: URL,
        imageID: UUID
    ) async throws -> StoredImageFile {

        guard sourceURL.isFileURL,
               FileManager.default.fileExists(atPath: sourceURL.path),
               FileManager.default.isReadableFile(atPath: sourceURL.path) else {

            throw ImageStorageError.sourceUnavailable
        }

         
        guard let imageSource = CGImageSourceCreateWithURL(
            sourceURL as CFURL,
            nil
        ),
        let imageType = CGImageSourceGetType(imageSource),
        let type = UTType(imageType as String),
        type.conforms(to: .image) else {

            throw ImageStorageError.unsupportedImage
        }

         
        let fileExtension: String

        if sourceURL.pathExtension.isEmpty {

            guard let preferredExtension = type.preferredFilenameExtension else {
                throw ImageStorageError.unsupportedImage
            }

            fileExtension = preferredExtension

        } else {

            fileExtension = sourceURL.pathExtension
        }

        guard fileExtension.unicodeScalars.allSatisfy({
            CharacterSet.alphanumerics.contains($0)
        }) else {
            throw ImageStorageError.unsupportedImage
        }

        let storageKey =
            "Originals/\(imageID.uuidString).\(fileExtension)"

        let destinationURL = try url(
            for: storageKey
        )

        let temporaryURL = destinationURL
            .deletingLastPathComponent()
            .appendingPathComponent(
                ".\(UUID().uuidString).tmp"
            )

        do {

             
            try  FileManager.default.copyItem(
                at: sourceURL,
                to: temporaryURL
            )

             
            try  FileManager.default.moveItem(
                at: temporaryURL,
                to: destinationURL
            )

            return try storedFile(
                at: destinationURL,
                key: storageKey
            )

        } catch {

            try?  FileManager.default.removeItem(
                at: temporaryURL
            )

            throw mapWriteError(error)
        }
    }


     

    public func createThumbnail(
        for originalKey: String,
        imageID: UUID
    ) async throws -> StoredImageFile {

        let originalURL = try url(
            for: originalKey
        )

        guard  FileManager.default.fileExists(
            atPath: originalURL.path
        ) else {
            throw ImageStorageError.fileNotFound
        }

        guard let imageSource = CGImageSourceCreateWithURL(
            originalURL as CFURL,
            nil
        ) else {

            throw ImageStorageError.fileReadFailed(
                underlying: CocoaError(.fileReadCorruptFile)
            )
        }

         
        let options: [CFString: Any] = [

            kCGImageSourceCreateThumbnailFromImageAlways: true,

            kCGImageSourceCreateThumbnailWithTransform: true,

            kCGImageSourceThumbnailMaxPixelSize:
                maximumThumbnailPixelSize,

            kCGImageSourceShouldCacheImmediately: true
        ]

        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(
            imageSource,
            0,
            options as CFDictionary
        ) else {

            throw ImageStorageError.thumbnailGenerationFailed(
                underlying: CocoaError(.fileReadCorruptFile)
            )
        }

        let storageKey =
            "Thumbnails/\(imageID.uuidString).jpg"

        let destinationURL = try url(
            for: storageKey
        )

        let temporaryURL = destinationURL
            .deletingLastPathComponent()
            .appendingPathComponent(
                ".\(UUID().uuidString).tmp.jpg"
            )

        guard let destination = CGImageDestinationCreateWithURL(
            temporaryURL as CFURL,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {

            throw ImageStorageError.thumbnailGenerationFailed(
                underlying: CocoaError(.fileWriteUnknown)
            )
        }

        CGImageDestinationAddImage(
            destination,
            thumbnail,
            [
                kCGImageDestinationLossyCompressionQuality:
                    jpegQuality
            ] as CFDictionary
        )

        guard CGImageDestinationFinalize(destination) else {

            try?  FileManager.default.removeItem(at: temporaryURL)

            throw ImageStorageError.thumbnailGenerationFailed(
                underlying: CocoaError(.fileWriteUnknown)
            )
        }

        do {

            if  FileManager.default.fileExists(
                atPath: destinationURL.path
            ) {
                try  FileManager.default.removeItem(
                    at: destinationURL
                )
            }

            try  FileManager.default.moveItem(
                at: temporaryURL,
                to: destinationURL
            )

            return try storedFile(
                at: destinationURL,
                key: storageKey
            )

        } catch {

            try?  FileManager.default.removeItem(
                at: temporaryURL
            )

            throw mapWriteError(error)
        }
    }


     

    nonisolated public func url(
        for storageKey: String
    ) throws -> URL {

        let components = storageKey.split(
            separator: "/",
            omittingEmptySubsequences: false
        )

        guard components.count == 2,
              let directory = Directory(
                rawValue: String(components[0])
              ) else {

            throw ImageStorageError.invalidStorageKey
        }

        let filename = String(components[1])

        let fileURL = URL(
            fileURLWithPath: filename
        )

        let fileExtension = fileURL.pathExtension

        let filenameWithoutExtension =
            fileURL.deletingPathExtension().lastPathComponent

        guard let parsedUUID = UUID(
            uuidString: filenameWithoutExtension
        ),
        parsedUUID.uuidString == filenameWithoutExtension,
        !fileExtension.isEmpty,
        fileExtension.unicodeScalars.allSatisfy({
            CharacterSet.alphanumerics.contains($0)
        }) else {

            throw ImageStorageError.invalidStorageKey
        }

        if directory == .thumbnails &&
            fileExtension.lowercased() != "jpg" {

            throw ImageStorageError.invalidStorageKey
        }

        let directoryURL = rootDirectory
            .appendingPathComponent(
                directory.rawValue,
                isDirectory: true
            )

        let resolvedURL = directoryURL
            .appendingPathComponent(filename)
            .standardizedFileURL

        guard resolvedURL.deletingLastPathComponent()
                == directoryURL.standardizedFileURL else {

            throw ImageStorageError.invalidStorageKey
        }

         
        if  FileManager.default.fileExists(
            atPath: resolvedURL.path
        ) {

            let values = try? resolvedURL.resourceValues(
                forKeys: [.isSymbolicLinkKey]
            )

            if values?.isSymbolicLink == true {
                throw ImageStorageError.invalidStorageKey
            }
        }

        return resolvedURL
    }


     

    public func deleteFiles(
        for imageID: UUID
    ) async throws {

        for directory in [
            Directory.originals,
            Directory.thumbnails
        ] {

            let directoryURL = rootDirectory
                .appendingPathComponent(
                    directory.rawValue,
                    isDirectory: true
                )

            let contents: [URL]

            do {

                contents = try  FileManager.default.contentsOfDirectory(
                    at: directoryURL,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                )

            } catch {

                throw ImageStorageError.fileWriteFailed(
                    underlying: error
                )
            }

            for fileURL in contents {

                let filename = fileURL
                    .deletingPathExtension()
                    .lastPathComponent

                guard filename == imageID.uuidString else {
                    continue
                }

                do {

                    try  FileManager.default.removeItem(
                        at: fileURL
                    )

                } catch {

                    throw ImageStorageError.fileWriteFailed(
                        underlying: error
                    )
                }
            }
        }
    }


     

    private func storedFile(
        at fileURL: URL,
        key: String
    ) throws -> StoredImageFile {

        do {

            let attributes = try  FileManager.default.attributesOfItem(
                atPath: fileURL.path
            )

            guard let size = attributes[.size] as? NSNumber else {

                throw ImageStorageError.fileReadFailed(
                    underlying: CocoaError(.fileReadUnknown)
                )
            }

            return StoredImageFile(
                storageKey: key,
                byteCount: size.int64Value
            )

        } catch let error as ImageStorageError {

            throw error

        } catch {

            throw ImageStorageError.fileReadFailed(
                underlying: error
            )
        }
    }


    private func mapWriteError(
        _ error: Error
    ) -> ImageStorageError {

        let nsError = error as NSError

        if nsError.domain == NSCocoaErrorDomain &&
            nsError.code == NSFileWriteOutOfSpaceError {

            return .insufficientStorage
        }

        if nsError.domain == NSPOSIXErrorDomain &&
            nsError.code == Int(ENOSPC) {

            return .insufficientStorage
        }

        return .fileWriteFailed(
            underlying: error
        )
    }
}


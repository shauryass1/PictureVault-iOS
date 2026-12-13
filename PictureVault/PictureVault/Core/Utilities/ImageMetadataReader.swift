import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated struct ImageMetadata: Sendable, Equatable {

    let pixelWidth: Int?
    let pixelHeight: Int?
    let contentType: String
    let preferredFileExtension: String?

    let capturedAt: Date?
    let latitude: Double?
    let longitude: Double?
}

nonisolated enum ImageMetadataReaderError: Error {

    case invalidFileURL
    case sourceUnavailable
    case unsupportedImage
}

nonisolated enum ImageMetadataReader {

    static func read(from fileURL: URL) async throws -> ImageMetadata {
        guard fileURL.isFileURL else {
            throw ImageMetadataReaderError.invalidFileURL
        }

        let task = Task.detached(priority: .utility) {
            try Task.checkCancellation()

            let metadata = try readMetadata(from: fileURL)

            try Task.checkCancellation()

            return metadata
        }

        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private static func readMetadata(
        from fileURL: URL
    ) throws -> ImageMetadata {

        guard FileManager.default.isReadableFile(
            atPath: fileURL.path
        ) else {
            throw ImageMetadataReaderError.sourceUnavailable
        }

        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]

        guard let source = CGImageSourceCreateWithURL(
            fileURL as CFURL,
            options as CFDictionary
        ),
        CGImageSourceGetCount(source) > 0,
        let typeIdentifier = CGImageSourceGetType(source),
        let type = UTType(typeIdentifier as String),
        type.conforms(to: .image) else {
            throw ImageMetadataReaderError.unsupportedImage
        }

        let properties =
            CGImageSourceCopyPropertiesAtIndex(
                source,
                0,
                options as CFDictionary
            ) as? [String: Any] ?? [:]

        let pixelWidth =
            properties[kCGImagePropertyPixelWidth as String] as? Int

        let pixelHeight =
            properties[kCGImagePropertyPixelHeight as String] as? Int

        let capturedAt = readCaptureDate(from: properties)
        let location = readLocation(from: properties)

        return ImageMetadata(
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            contentType: type.identifier,
            preferredFileExtension: type.preferredFilenameExtension,
            capturedAt: capturedAt,
            latitude: location.latitude,
            longitude: location.longitude
        )
    }

    // MARK: - Capture Date

    private static func readCaptureDate(
        from properties: [String: Any]
    ) -> Date? {

        guard let exif = properties[
            kCGImagePropertyExifDictionary as String
        ] as? [String: Any],
        let dateString = exif[
            kCGImagePropertyExifDateTimeOriginal as String
        ] as? String,
        let offset = exif[
            "OffsetTimeOriginal"
        ] as? String else {
            return nil
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ssXXXXX"
        formatter.isLenient = false

        return formatter.date(from: dateString + offset)
    }

    // MARK: - GPS Location

    private static func readLocation(
        from properties: [String: Any]
    ) -> (latitude: Double?, longitude: Double?) {

        guard let gps = properties[
            kCGImagePropertyGPSDictionary as String
        ] as? [String: Any],

        let latitude = gps[
            kCGImagePropertyGPSLatitude as String
        ] as? Double,

        let latitudeRef = gps[
            kCGImagePropertyGPSLatitudeRef as String
        ] as? String,

        let longitude = gps[
            kCGImagePropertyGPSLongitude as String
        ] as? Double,

        let longitudeRef = gps[
            kCGImagePropertyGPSLongitudeRef as String
        ] as? String else {
            return (nil, nil)
        }

        let northSouth = latitudeRef.uppercased()
        let eastWest = longitudeRef.uppercased()

        guard ["N", "S"].contains(northSouth),
              ["E", "W"].contains(eastWest),
              (0...90).contains(latitude),
              (0...180).contains(longitude) else {
            return (nil, nil)
        }

        let signedLatitude =
            northSouth == "S" ? -latitude : latitude

        let signedLongitude =
            eastWest == "W" ? -longitude : longitude

        return (signedLatitude, signedLongitude)
    }
}

import Foundation


public enum ImageStorageError: Error, LocalizedError{
    case unsupportedImage
    case sourceUnavailable
    case destinationUnavailable
    case insufficientStorage
    case fileWriteFailed(underlying: Error)
    case fileReadFailed(underlying: Error)
    case thumbnailGenerationFailed(underlying: Error)
    case fileNotFound
    case invalidStorageKey
    
    public var errorDescription: String?{
        switch self{
        case .unsupportedImage:
            return "Unsupported Image Format"
        case .sourceUnavailable:
            return "Source Image is Unavailable"
        case .destinationUnavailable:
            return "Storage directory is Unavailable"
        case .insufficientStorage:
            return "Insufficient Storage"
        case .fileWriteFailed(underlying: let error):
            return "File Write Failed: \(error.localizedDescription)"
        case .fileReadFailed(underlying: let error):
            return "File Read Failed: \(error.localizedDescription)"
        case .thumbnailGenerationFailed(underlying: let error):
            return "Thumbnail Generation Failed: \(error.localizedDescription)"
        case .fileNotFound:
            return "Stored Image File Not Found."
        case .invalidStorageKey:
            return "Invalid StorageKey"
        }
    }
}

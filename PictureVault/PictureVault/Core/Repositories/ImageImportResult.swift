import Foundation

@MainActor
enum ImageImportResult {

    case imported(ArchivedImage)
    case alreadyPresent(ArchivedImage)
}

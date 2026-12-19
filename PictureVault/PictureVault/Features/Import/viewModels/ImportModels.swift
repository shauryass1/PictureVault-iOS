
import Foundation

enum ImportState {
    case idle
    case selecting
    case importing
    case completed(ImportSummary)
    case failed(String)
}

enum PhotoImportStatus {
    case imported
    case alreadyPresent
    case failed(String)
}

struct PhotoImportResult: Identifiable {
    let id: UUID
    let filename: String
    let status: PhotoImportStatus
    let cleanupWarning: String?

    init(
        id: UUID,
        filename: String,
        status: PhotoImportStatus,
        cleanupWarning: String? = nil
    ) {
        self.id = id
        self.filename = filename
        self.status = status
        self.cleanupWarning = cleanupWarning
    }
}

struct ImportSummary {
    let results: [PhotoImportResult]

    var importedCount: Int {
        results.filter {
            if case .imported = $0.status { return true }
            return false
        }.count
    }

    var alreadyPresentCount: Int {
        results.filter {
            if case .alreadyPresent = $0.status { return true }
            return false
        }.count
    }

    var failedCount: Int {
        results.filter {
            if case .failed = $0.status { return true }
            return false
        }.count
    }

    var totalCount: Int {
        results.count
    }
}

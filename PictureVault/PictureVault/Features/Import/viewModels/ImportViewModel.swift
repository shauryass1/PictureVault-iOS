
import Foundation
import PhotosUI
import SwiftUI
import Combine

@MainActor
final class ImportViewModel: ObservableObject {
    @Published var selectedItems: [PhotosPickerItem] = []
    @Published private(set) var state: ImportState = .idle
    @Published private(set) var results: [PhotoImportResult] = []
    @Published private(set) var completedCount = 0
    @Published private(set) var totalCount = 0
    @Published private(set) var isImporting = false

    private let provider: PhotosImportProvider
    private let repository: VaultImporting
    private var failedItems: [UUID: PhotosPickerItem] = [:]

    init(
        provider: PhotosImportProvider? = nil,
        repository: VaultImporting
    ) {
        self.provider = provider ?? PhotosImportProvider()
        self.repository = repository
    }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }

    func importSelectedPhotos() async {

        guard !selectedItems.isEmpty, !isImporting else {
            return
        }

        isImporting = true
        state = .importing

        results = []
        failedItems = [:]
        completedCount = 0
        totalCount = selectedItems.count




        for item in selectedItems {

            let result = await importSinglePhoto(item)

            results.append(result)
            if case .failed = result.status {
                failedItems[result.id] = item
            }
            completedCount += 1
        }

        let summary = ImportSummary(results: results)

        state = .completed(summary)
        isImporting = false
        selectedItems = []
    }

    func retryFailedImport(id: UUID) async {
        guard !isImporting, let item = failedItems[id],
              let resultIndex = results.firstIndex(where: { $0.id == id }) else {
            return
        }

        isImporting = true
        let retriedResult = await importSinglePhoto(item)
        results[resultIndex] = PhotoImportResult(
            id: id,
            filename: retriedResult.filename,
            status: retriedResult.status,
            cleanupWarning: retriedResult.cleanupWarning
        )
        if case .failed = retriedResult.status {
            failedItems[id] = item
        } else {
            failedItems[id] = nil
        }
        state = .completed(ImportSummary(results: results))
        isImporting = false
    }

    private func importSinglePhoto(
        _ item: PhotosPickerItem
    ) async -> PhotoImportResult {
        do {
            let source = try await provider.loadPhoto(from: item)

            let request = PhotoImportRequest(
                sourceURL: source.url,
                sourceIdentifier: source.sourceIdentifier,
                originalFilename: source.originalFilename,
                sourceType: "photos",
                capturedAt: nil,
                location: nil
            )

            let status: PhotoImportStatus
            do {
                switch try await repository.importPhoto(request) {
                case .imported:
                    status = .imported
                case .alreadyPresent:
                    status = .alreadyPresent
                }
            } catch {
                status = .failed(error.localizedDescription)
            }

            var cleanupWarning: String?
            do {
                try await source.cleanup()
            } catch {
                cleanupWarning = "Temporary import file cleanup failed: \(error.localizedDescription)"
            }

            return PhotoImportResult(
                id: UUID(),
                filename: source.originalFilename,
                status: status,
                cleanupWarning: cleanupWarning
            )
        } catch {
            return PhotoImportResult(
                id: UUID(),
                filename: "Selected photo",
                status: .failed(error.localizedDescription)
            )
        }
    }


    func reset() {
        guard !isImporting else { return }

        state = .idle
        results = []
        selectedItems = []
        failedItems = [:]
        completedCount = 0
        totalCount = 0
    }
}

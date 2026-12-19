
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
            status: retriedResult.status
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

        var loadedSource: PhotoImportSource?

        defer {
            loadedSource?.cleanup()
        }

        do {
            let source = try await provider.loadPhoto(from: item)
            loadedSource = source

            let request = PhotoImportRequest(
                sourceURL: source.url,
                sourceIdentifier: source.sourceIdentifier,
                originalFilename: source.originalFilename,
                sourceType: "photos",
                capturedAt: nil,
                location: nil
            )

            let outcome = try await repository.importPhoto(request)

            switch outcome {
            case .imported:
                return PhotoImportResult(
                    id: UUID(),
                    filename: source.originalFilename,
                    status: .imported
                )

            case .alreadyPresent:
                return PhotoImportResult(
                    id: UUID(),
                    filename: source.originalFilename,
                    status: .alreadyPresent
                )
            }

        } catch {
            return PhotoImportResult(
                id: UUID(),
                filename: loadedSource?.originalFilename ?? "Selected photo",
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

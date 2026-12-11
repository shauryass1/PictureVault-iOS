import Foundation

nonisolated struct StagedImportSource: Sendable {

    let directoryURL: URL
    let fileURL: URL
}

nonisolated enum ImportSourceStagerError: Error {

    case invalidSource
}

nonisolated enum ImportSourceStager {

    static func stage(
        from sourceURL: URL
    ) async throws -> StagedImportSource {

        let task = Task.detached(priority: .utility) {

            try Task.checkCancellation()

            guard sourceURL.isFileURL else {
                throw ImportSourceStagerError.invalidSource
            }

            let fileManager = FileManager.default

            let values = try sourceURL.resourceValues(
                forKeys: [.isRegularFileKey]
            )

            guard values.isRegularFile == true,
                  fileManager.isReadableFile(
                    atPath: sourceURL.path
                  ) else {
                throw ImportSourceStagerError.invalidSource
            }

            let directory = fileManager.temporaryDirectory
                .appendingPathComponent(
                    "PictureVaultImport-\(UUID().uuidString)",
                    isDirectory: true
                )

            let stagedURL = directory
                .appendingPathComponent(
                    sourceURL.lastPathComponent
                )

            do {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: false
                )

                try fileManager.copyItem(
                    at: sourceURL,
                    to: stagedURL
                )

                try Task.checkCancellation()

                return StagedImportSource(
                    directoryURL: directory,
                    fileURL: stagedURL
                )

            } catch {
                try? fileManager.removeItem(at: directory)
                throw error
            }
        }

        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    static func cleanup(
        _ source: StagedImportSource
    ) {
        try? FileManager.default.removeItem(
            at: source.directoryURL
        )
    }
}

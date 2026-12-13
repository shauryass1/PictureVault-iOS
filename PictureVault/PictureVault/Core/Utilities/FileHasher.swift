import Foundation
import CryptoKit

nonisolated enum FileHasher {

    static func sha256(for fileURL: URL) async throws -> String {
        guard fileURL.isFileURL else {
            throw URLError(.badURL)
        }

        let task = Task.detached(priority: .utility) {
            let fileHandle = try FileHandle(
                forReadingFrom: fileURL
            )

            defer {
                try? fileHandle.close()
            }

            var hasher = SHA256()
            let chunkSize = 64 * 1024

            while true {
                try Task.checkCancellation()

                guard let chunk = try fileHandle.read(
                    upToCount: chunkSize
                ), !chunk.isEmpty else {
                    break
                }

                hasher.update(data: chunk)
            }

            let digest = hasher.finalize()

            return digest.map {
                String(format: "%02x", Int($0))
            }.joined()
        }

        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }
}

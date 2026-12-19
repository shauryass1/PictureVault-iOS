import SwiftUI
import UIKit

struct VaultFileImageView: View {
    let url: URL

    @State private var imageData: Data?
    @State private var loadError: String?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else if let loadError {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.title2)
                    Text("Preview unavailable")
                        .font(.caption)
                    Text(loadError)
                        .font(.caption2)
                        .multilineTextAlignment(.center)
                    Button("Retry") {
                        Task { await loadImage() }
                    }
                    .font(.caption)
                }
                .foregroundStyle(.secondary)
                .padding()
            } else if isLoading {
                ProgressView("Loading preview…")
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.secondary.opacity(0.12))
                    .overlay {
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .task(id: url) {
            await loadImage()
        }
    }

    @MainActor
    private func loadImage() async {
        imageData = nil
        loadError = nil
        isLoading = true
        defer { isLoading = false }

        do {
            let readTask = Task.detached(priority: .utility) {
                try Data(contentsOf: url)
            }
            let data = try await withTaskCancellationHandler {
                try await readTask.value
            } onCancel: {
                readTask.cancel()
            }
            try Task.checkCancellation()
            guard UIImage(data: data) != nil else {
                throw VaultPreviewError.invalidImage
            }
            imageData = data
        } catch is CancellationError {
            return
        } catch {
            loadError = error.localizedDescription
        }
    }
}

private enum VaultPreviewError: LocalizedError {
    case invalidImage

    var errorDescription: String? {
        "The stored file is not a readable image."
    }
}

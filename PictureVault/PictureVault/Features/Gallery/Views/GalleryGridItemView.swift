import SwiftUI

struct GalleryGridItemView: View {
    let image: ArchivedImage
    let repository: any ImageRepositoryProtocol

    @State private var thumbnailURL: URL?
    @State private var thumbnailError: String?
    @State private var isLoadingThumbnail = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let thumbnailError {
                    VStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle")
                        Text("Thumbnail unavailable")
                            .font(.caption2)
                        Text(thumbnailError)
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                        Button("Retry") {
                            Task { await loadThumbnail() }
                        }
                        .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.secondary.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel(thumbnailError)
                } else if let thumbnailURL {
                    VaultFileImageView(url: thumbnailURL)
                } else if isLoadingThumbnail {
                    ProgressView("Loading thumbnail…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.secondary.opacity(0.15))
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "photo")
                        Text("Thumbnail unavailable")
                            .font(.caption2)
                        Button("Retry") {
                            Task { await loadThumbnail() }
                        }
                        .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.secondary.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(image.originalFileName)
                .font(.caption)
                .lineLimit(1)
                .foregroundStyle(.primary)
        }
        .task(id: image.id) {
            await loadThumbnail()
        }
    }

    @MainActor
    private func loadThumbnail() async {
        isLoadingThumbnail = true
        defer { isLoadingThumbnail = false }
        thumbnailError = nil
        thumbnailURL = nil
        do {
            thumbnailURL = try await repository.thumbnailURL(for: image.id)
        } catch {
            thumbnailError = error.localizedDescription
        }
    }
}

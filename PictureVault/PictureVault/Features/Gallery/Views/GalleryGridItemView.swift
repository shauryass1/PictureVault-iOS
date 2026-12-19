import SwiftUI

struct GalleryGridItemView: View {
    let image: ArchivedImage
    let repository: any ImageRepositoryProtocol

    @State private var thumbnailURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let thumbnailURL {
                    VaultFileImageView(url: thumbnailURL)
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.secondary.opacity(0.15))
                        .overlay {
                            Image(systemName: "photo")
                                .foregroundStyle(.secondary)
                        }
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
            do {
                thumbnailURL = try await repository.thumbnailURL(for: image.id)
            } catch {
                thumbnailURL = nil
            }
        }
    }
}

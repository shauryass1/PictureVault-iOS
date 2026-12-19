import SwiftUI
import UIKit

struct VaultFileImageView: View {
    let url: URL

    @State private var imageData: Data?

    var body: some View {
        Group {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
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
            imageData = try? await Task.detached(priority: .utility) {
                try Data(contentsOf: url)
            }.value
        }
    }
}

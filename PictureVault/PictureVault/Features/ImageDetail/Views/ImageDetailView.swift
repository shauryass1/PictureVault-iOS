import SwiftUI

struct ImageDetailView: View {
    let onDeleted: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ImageDetailViewModel
    @State private var isConfirmingDelete = false

    init(
        imageID: UUID,
        repository: any ImageRepositoryProtocol,
        onDeleted: @escaping () -> Void
    ) {
        self.onDeleted = onDeleted
        _viewModel = State(
            initialValue: ImageDetailViewModel(
                imageID: imageID,
                repository: repository
            )
        )
    }

    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView("Loading image…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage = viewModel.loadErrorMessage, viewModel.image == nil {
                ContentUnavailableView {
                    Label("Image unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Retry") {
                        Task { await viewModel.load() }
                    }
                }
            } else if let image = viewModel.image {
                detailContent(image)
            }
        }
        .navigationTitle("Image Details")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.load()
        }
        .confirmationDialog(
            "Remove this item from PictureVault?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete from PictureVault", role: .destructive) {
                Task {
                    if await viewModel.delete() {
                        onDeleted()
                        dismiss()
                    }
                }
            }
        } message: {
            Text("The original in Photos will not be deleted.")
        }
        .alert(
            "Could not delete image",
            isPresented: Binding(
                get: { viewModel.deleteErrorMessage != nil },
                set: { if !$0 { viewModel.clearDeleteError() } }
            )
        ) {
            Button("OK", role: .cancel) {
                viewModel.clearDeleteError()
            }
        } message: {
            Text(viewModel.deleteErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private func detailContent(_ image: ArchivedImage) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let errorMessage = viewModel.loadErrorMessage {
                    ContentUnavailableView {
                        Label("Preview unavailable", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Retry preview") {
                            Task { await viewModel.load() }
                        }
                    }
                }

                if let contentURL = viewModel.contentURL {
                    VaultFileImageView(url: contentURL)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    if viewModel.loadErrorMessage == nil {
                        ContentUnavailableView(
                            "Preview unavailable",
                            systemImage: "photo"
                        )
                        .frame(height: 240)
                    }
                }

                metadataRow("Filename", value: image.originalFileName)
                metadataRow("Type", value: image.fileExtension.uppercased())
                metadataRow("Source", value: image.sourceType.rawValue.capitalized)
                metadataRow(
                    "Imported",
                    value: image.importedAt.formatted(date: .abbreviated, time: .shortened)
                )
                if let capturedAt = image.capturedAt {
                    metadataRow(
                        "Captured",
                        value: capturedAt.formatted(date: .abbreviated, time: .shortened)
                    )
                }
                if let width = image.pixelWidth, let height = image.pixelHeight {
                    metadataRow("Dimensions", value: "\(width) × \(height)")
                }
                if image.fileSizeBytes > 0 {
                    metadataRow(
                        "Original size",
                        value: ByteCountFormatter.string(
                            fromByteCount: image.fileSizeBytes,
                            countStyle: .file
                        )
                    )
                }
                if let notes = image.notes, !notes.isEmpty {
                    metadataRow("Notes", value: notes)
                }
                if !image.tags.isEmpty {
                    metadataRow(
                        "Tags",
                        value: image.tags.map(\.name).joined(separator: ", ")
                    )
                }

                Button("Delete from PictureVault", role: .destructive) {
                    isConfirmingDelete = true
                }
                .disabled(viewModel.isDeleting)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
            }
            .padding()
        }
    }

    private func metadataRow(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

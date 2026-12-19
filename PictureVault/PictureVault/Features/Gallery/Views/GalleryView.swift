import SwiftUI

struct GalleryView: View {
    let repository: any ImageRepositoryProtocol
    let refreshTrigger: Int
    let onImport: () -> Void
    let onImageDeleted: () -> Void

    @State private var viewModel: GalleryViewModel

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init(
        repository: any ImageRepositoryProtocol,
        refreshTrigger: Int,
        onImport: @escaping () -> Void,
        onImageDeleted: @escaping () -> Void
    ) {
        self.repository = repository
        self.refreshTrigger = refreshTrigger
        self.onImport = onImport
        self.onImageDeleted = onImageDeleted
        _viewModel = State(
            initialValue: GalleryViewModel(repository: repository)
        )
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Gallery")
                .navigationDestination(for: UUID.self) { imageID in
                    ImageDetailView(
                        imageID: imageID,
                        repository: repository,
                        onDeleted: {
                            onImageDeleted()
                            Task { await viewModel.load() }
                        }
                    )
                }
                .task(id: refreshTrigger) {
                    await viewModel.load()
                }
                .refreshable {
                    await viewModel.load()
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.images.isEmpty {
            ProgressView("Loading your vault…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage = viewModel.errorMessage {
            ContentUnavailableView {
                Label("Gallery unavailable", systemImage: "exclamationmark.triangle")
            } description: {
                Text(errorMessage)
            } actions: {
                Button("Retry") {
                    Task { await viewModel.load() }
                }
                .buttonStyle(.borderedProminent)
            }
        } else if viewModel.images.isEmpty {
            ContentUnavailableView {
                Label("Your vault is empty", systemImage: "photo.on.rectangle.angled")
            } description: {
                Text("Import photos to start building your PictureVault.")
            } actions: {
                Button("Import Photos", action: onImport)
                    .buttonStyle(.borderedProminent)
            }
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(viewModel.images, id: \.id) { image in
                        NavigationLink(value: image.id) {
                            GalleryGridItemView(
                                image: image,
                                repository: repository
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
        }
    }
}

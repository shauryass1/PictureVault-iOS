
import SwiftUI
import PhotosUI

struct ImportView: View {

    @StateObject private var viewModel: ImportViewModel
    private let repository: VaultImporting
    private let onImportCompleted: () -> Void

    init(
        repository: VaultImporting,
        onImportCompleted: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(
            wrappedValue: ImportViewModel(repository: repository)
        )
        self.repository = repository
        self.onImportCompleted = onImportCompleted
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {

                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 55))
                    .foregroundStyle(.blue)

                Text("Import Photos")
                    .font(.title2.bold())

                Text("Select one or multiple photos to add them to your PictureVault.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                PhotosPicker(
                    selection: $viewModel.selectedItems,
                    maxSelectionCount: nil,
                    matching: .images
                ) {
                    Label(
                        "Choose Photos",
                        systemImage: "photo.badge.plus"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isImporting)

                if !viewModel.selectedItems.isEmpty {
                    Text("\(viewModel.selectedItems.count) photos selected")
                        .foregroundStyle(.secondary)

                    Button {
                        Task {
                            await viewModel.importSelectedPhotos()
                            onImportCompleted()
                        }
                    } label: {
                        Text("Import Selected Photos")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isImporting)
                }

                if viewModel.isImporting {
                    ImportProgressView(
                        completed: viewModel.completedCount,
                        total: viewModel.totalCount,
                        progress: viewModel.progress
                    )
                }

                if case .completed(let summary) = viewModel.state {
                    ImportResultView(
                        summary: summary,
                        onDone: { viewModel.reset() },
                        onRetry: { id in
                            Task {
                                await viewModel.retryFailedImport(id: id)
                                onImportCompleted()
                            }
                        }
                    )
                }

                NavigationLink {
                    CameraCaptureView(
                        repository: repository,
                        onImportCompleted: onImportCompleted
                    )
                } label: {
                    Label("Capture with Camera", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isImporting)

                Spacer()
            }
            .padding()
            .navigationTitle("PictureVault")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

import SwiftUI

struct HomeView: View {
    let repository: any ImageRepositoryProtocol
    let refreshTrigger: Int
    let onImport: () -> Void
    let onImageDeleted: () -> Void

    var body: some View {
        GalleryView(
            repository: repository,
            refreshTrigger: refreshTrigger,
            onImport: onImport,
            onImageDeleted: onImageDeleted
        )
    }
}

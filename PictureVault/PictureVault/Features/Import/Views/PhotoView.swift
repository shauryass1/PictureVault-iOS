import SwiftUI

struct PhotoView: View {
    let repository: VaultImporting
    let onImportCompleted: () -> Void

    var body: some View {
        ImportView(
            repository: repository,
            onImportCompleted: onImportCompleted
        )
    }
}


import SwiftUI

struct ImportProgressView: View {

    let completed: Int
    let total: Int
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {

            HStack {
                Text("Importing photos...")
                    .font(.headline)

                Spacer()

                Text("\(completed)/\(total)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            ProgressView(value: progress)
                .progressViewStyle(.linear)

            Text("Please keep PictureVault open while importing.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

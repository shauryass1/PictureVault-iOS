
import SwiftUI

struct ImportResultView: View {

    let summary: ImportSummary
    let onDone: () -> Void
    let onRetry: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            Text("Import completed")
                .font(.title3.bold())

            resultRow(
                title: "Successfully imported",
                count: summary.importedCount,
                symbol: "checkmark.circle.fill",
                color: .green
            )

            resultRow(
                title: "Already present",
                count: summary.alreadyPresentCount,
                symbol: "doc.on.doc",
                color: .orange
            )

            resultRow(
                title: "Failed",
                count: summary.failedCount,
                symbol: "exclamationmark.circle.fill",
                color: .red
            )

            Divider()

            Text("Import details")
                .font(.headline)

            ForEach(summary.results) { result in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(result.filename)
                            .font(.subheadline)
                            .lineLimit(2)

                        switch result.status {
                        case .imported:
                            Label("Imported", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)

                        case .alreadyPresent:
                            Label("Already present", systemImage: "doc.on.doc")
                                .foregroundStyle(.orange)

                        case .failed(let message):
                            Label(message, systemImage: "exclamationmark.circle")
                                .foregroundStyle(.red)
                            Button("Retry") {
                                onRetry(result.id)
                            }
                            .buttonStyle(.bordered)
                        }

                        if let cleanupWarning = result.cleanupWarning {
                            Label(
                                cleanupWarning,
                                systemImage: "exclamationmark.triangle"
                            )
                            .foregroundStyle(.orange)
                        }
                    }

                    Spacer()
                }
                .font(.caption)
            }

            Button("Done", action: onDone)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding()
        .background(.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func resultRow(
        title: String,
        count: Int,
        symbol: String,
        color: Color
    ) -> some View {
        HStack {
            Label(title, systemImage: symbol)
                .foregroundStyle(color)

            Spacer()

            Text("\(count)")
                .bold()
                .monospacedDigit()
        }
    }
}

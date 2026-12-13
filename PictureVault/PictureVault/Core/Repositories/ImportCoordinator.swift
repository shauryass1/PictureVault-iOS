import Foundation

@MainActor
final class ImportCoordinator {

    private var isImporting = false

    private var waiters: [
        CheckedContinuation<Void, Never>
    ] = []

    func acquire() async {
        if !isImporting {
            isImporting = true
            return
        }

        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func release() {
        if waiters.isEmpty {
            isImporting = false
        } else {
            let next = waiters.removeFirst()
            next.resume()
        }
    }
}

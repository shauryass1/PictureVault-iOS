import SwiftUI
import SwiftData

@main
struct PictureVaultApp: App {
    @State private var startup = Startup.make()

    var body: some Scene {
        WindowGroup {
            switch startup {
            case .ready(let dependencies):
                VaultRootView(dependencies: dependencies)
            case .failed(let message):
                VaultUnavailableView(message: message) {
                    startup = Startup.make()
                }
            }
        }
    }
}

private struct VaultRootView: View {
    let dependencies: AppDependencies

    var body: some View {
        MainTabView()
            .environment(dependencies)
            .modelContainer(dependencies.persistenceController.container)
            .task {
                await dependencies.recoverPendingOperations()
            }
            .alert(
                "Recovery needs attention",
                isPresented: Binding(
                    get: { dependencies.recoveryMessage != nil },
                    set: { if !$0 { dependencies.dismissRecoveryMessage() } }
                )
            ) {
                Button("OK", role: .cancel) {
                    dependencies.dismissRecoveryMessage()
                }
            } message: {
                Text(dependencies.recoveryMessage ?? "")
            }
    }
}

enum Startup {
    case ready(AppDependencies)
    case failed(String)

    @MainActor
    static func make() -> Startup {
        do {
            return .ready(try AppDependencies.make())
        } catch {
            let message = (error as? LocalizedError)?.errorDescription
                ?? "Please restart the app."
            return .failed(message)
        }
    }
}

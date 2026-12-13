import SwiftUI
import SwiftData

@main
struct PictureVaultApp: App {
    private let dependencies = AppDependencies.shared

    var body: some Scene {
        WindowGroup {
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
}

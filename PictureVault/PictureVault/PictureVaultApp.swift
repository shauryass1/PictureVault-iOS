
import SwiftUI
import SwiftData

@main
struct PictureVaultApp: App {
    private let dependencies = AppDependencies.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(dependencies)
                .modelContainer(dependencies.persistenceController.container)
        }
    }
}

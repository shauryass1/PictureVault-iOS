// xcode: set sdk=iOS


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
        }
    }
}

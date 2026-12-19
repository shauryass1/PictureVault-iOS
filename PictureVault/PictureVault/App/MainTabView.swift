import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var selectedTab: AppTab = .home
    @State private var galleryRefreshTrigger = 0

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                Text(selectedTab.title)
                    .font(.system(size: 34))
                    .foregroundStyle(.white)
                    .padding(.top, 20)
                    .padding(.bottom, 16)

                Group {
                    switch selectedTab {
                    case .home:
                        HomeView(
                            repository: dependencies.imageRepository,
                            refreshTrigger: galleryRefreshTrigger,
                            onImport: { selectedTab = .photo },
                            onImageDeleted: { galleryRefreshTrigger += 1 }
                        )

                    case .search:
                        SearchView()

                    case .photo:
                        PhotoView(
                            repository: ImageRepositoryVaultImporter(
                                repository: dependencies.imageRepository
                            ),
                            onImportCompleted: { galleryRefreshTrigger += 1 }
                        )

                    case .album:
                        AlbumView()

                    case .settings:
                        SettingsView()
                    }
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )

                CustomTabBar(selectedTab: $selectedTab)
            }
        }
    }
}

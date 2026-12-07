import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: AppTab = .home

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
                        HomeView()

                    case .search:
                        SearchView()

                    case .photo:
                        PhotoView()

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

#Preview {
    MainTabView()
}

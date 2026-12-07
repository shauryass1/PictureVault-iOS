import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: AppTab = .gallery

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
                    case .gallery:
                        GalleryView()

                    case .search:
                        SearchView()

                    case .importImages:
                        ImportView()

                    case .tags:
                        TagsView()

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

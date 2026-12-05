enum AppTab: String, CaseIterable {
    case home = "Home"
    case search = "Search"
    case photo = "Photo"
    case album = "Album"
    case settings = "Settings"

    var icon: String {
        switch self {
        case .home:
            return "house"
        case .search:
            return "magnifyingglass"
        case .photo:
            return "camera"
        case .album:
            return "photo.on.rectangle"
        case .settings:
            return "gearshape"
        }
    }

    var title: String {
        switch self {
        case .home:
            return "Photos"
        default:
            return rawValue
        }
    }
}

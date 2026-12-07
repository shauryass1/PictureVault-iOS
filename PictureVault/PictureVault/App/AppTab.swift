enum AppTab: String, CaseIterable {
    case gallery = "Gallery"
    case search = "Search"
    case importImages = "Import"
    case tags = "Tags"
    case settings = "Settings"

    var icon: String {
        switch self {
        case .gallery:
            return "square.grid.2x2"
        case .search:
            return "magnifyingglass"
        case .importImages:
            return "photo.badge.plus"
        case .tags:
            return "tag"
        case .settings:
            return "gearshape"
        }
    }

    var title: String {
        return rawValue
    }
}

import Foundation
import Observation

enum RootTab: String, CaseIterable, Hashable, Identifiable {
    case home
    case search
    case library
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .search: return "Search"
        case .library: return "Library"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "square.stack.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Handles `vinyl://` deep links from `VinylWidget` and notifications.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: RootTab = .home
    var isNowPlayingPresented: Bool = false
    var pendingPlaylistID: String?

    func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == AppGroupConfig.deepLinkScheme else { return }

        let destination = url.host?.lowercased() ?? ""
        switch destination {
        case "nowplaying":
            isNowPlayingPresented = true
        case "library":
            selectedTab = .library
        case "playlists":
            selectedTab = .library
            if let id = url.pathComponents.dropFirst().first {
                pendingPlaylistID = id
            }
        case "search":
            selectedTab = .search
        case "settings":
            selectedTab = .settings
        default:
            selectedTab = .home
        }
    }
}

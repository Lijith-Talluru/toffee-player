import Foundation
import Observation
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light (Warm Ivory)"
        case .dark: return "Dark (Matte Black)"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum NowPlayingDisplayStyle: String, CaseIterable, Identifiable, Codable {
    case toffeeMascot
    case albumArtwork
    case vinylDisc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .toffeeMascot: return "Singing Toffee"
        case .albumArtwork: return "Album Sleeve"
        case .vinylDisc: return "Vinyl Record"
        }
    }
}

/// Persistent user settings backed by `UserDefaults`.
@MainActor
@Observable
final class UserPreferences {
    private enum Keys {
        static let appearanceMode = "toffee.appearanceMode"
        static let nowPlayingStyle = "toffee.nowPlayingStyle.v2"
        static let hapticsEnabled = "toffee.hapticsEnabled"
        static let showRecentlyPlayed = "toffee.showRecentlyPlayed"
        static let showFavouriteTracks = "toffee.showFavouriteTracks"
        static let liveActivityEnabled = "toffee.customLiveActivityBannerEnabled"
        static let mascotMode = "toffee.mascotMode.v2"
        static let searchHistory = "toffee.searchHistory"
    }

    private let defaults: UserDefaults

    var appearanceMode: AppearanceMode {
        didSet { defaults.set(appearanceMode.rawValue, forKey: Keys.appearanceMode) }
    }

    var nowPlayingStyle: NowPlayingDisplayStyle {
        didSet { defaults.set(nowPlayingStyle.rawValue, forKey: Keys.nowPlayingStyle) }
    }

    var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    var showRecentlyPlayed: Bool {
        didSet { defaults.set(showRecentlyPlayed, forKey: Keys.showRecentlyPlayed) }
    }

    var showFavouriteTracks: Bool {
        didSet { defaults.set(showFavouriteTracks, forKey: Keys.showFavouriteTracks) }
    }

    var liveActivityEnabled: Bool {
        didSet { defaults.set(liveActivityEnabled, forKey: Keys.liveActivityEnabled) }
    }

    var mascotMode: ToffeeMascotMode {
        didSet { defaults.set(mascotMode.rawValue, forKey: Keys.mascotMode) }
    }

    var searchHistory: [String] {
        didSet { defaults.set(searchHistory, forKey: Keys.searchHistory) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawAppearance = defaults.string(forKey: Keys.appearanceMode),
           let parsed = AppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = parsed
        } else {
            self.appearanceMode = .light
        }

        if let rawStyle = defaults.string(forKey: Keys.nowPlayingStyle),
           let parsedStyle = NowPlayingDisplayStyle(rawValue: rawStyle) {
            self.nowPlayingStyle = parsedStyle
        } else {
            self.nowPlayingStyle = .toffeeMascot
        }

        if defaults.object(forKey: Keys.hapticsEnabled) != nil {
            self.hapticsEnabled = defaults.bool(forKey: Keys.hapticsEnabled)
        } else {
            self.hapticsEnabled = true
        }

        if defaults.object(forKey: Keys.showRecentlyPlayed) != nil {
            self.showRecentlyPlayed = defaults.bool(forKey: Keys.showRecentlyPlayed)
        } else {
            self.showRecentlyPlayed = true
        }

        if defaults.object(forKey: Keys.showFavouriteTracks) != nil {
            self.showFavouriteTracks = defaults.bool(forKey: Keys.showFavouriteTracks)
        } else {
            self.showFavouriteTracks = true
        }

        if defaults.object(forKey: Keys.liveActivityEnabled) != nil {
            self.liveActivityEnabled = defaults.bool(forKey: Keys.liveActivityEnabled)
        } else {
            self.liveActivityEnabled = false
        }

        if let rawMascotMode = defaults.string(forKey: Keys.mascotMode),
           let parsedMascot = ToffeeMascotMode(rawValue: rawMascotMode) {
            self.mascotMode = parsedMascot
        } else {
            self.mascotMode = .singing
        }

        self.searchHistory = defaults.stringArray(forKey: Keys.searchHistory) ?? []
    }

    func recordSearchQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var updated = searchHistory.filter { $0.caseInsensitiveCompare(trimmed) != .orderedSame }
        updated.insert(trimmed, at: 0)
        if updated.count > 10 {
            updated = Array(updated.prefix(10))
        }
        searchHistory = updated
    }

    func removeSearchQuery(_ query: String) {
        searchHistory.removeAll { $0 == query }
    }

    func clearSearchHistory() {
        searchHistory = []
    }
}

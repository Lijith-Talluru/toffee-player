import AppIntents
import Foundation
import MusicKit
@preconcurrency import SwiftData

/// AppEntity representing either a custom SwiftData playlist or an Apple Music library playlist
/// for Action Button, Shortcuts, and Siri selection.
struct ToffeePlaylistEntity: AppEntity {
    let id: String
    let name: String
    let subtitle: String
    let isLocalCustom: Bool

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Playlist"
    static var defaultQuery = ToffeePlaylistEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(subtitle)"
        )
    }
}

struct ToffeePlaylistEntityQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [ToffeePlaylistEntity.ID]) async throws -> [ToffeePlaylistEntity] {
        let all = try await suggestedEntities()
        return all.filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [ToffeePlaylistEntity] {
        var entities: [ToffeePlaylistEntity] = []

        // 1. Custom SwiftData playlists
        let descriptor = FetchDescriptor<LocalPlaylist>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        if let local = try? PersistenceController.shared.mainContext.fetch(descriptor) {
            entities.append(contentsOf: local.map {
                ToffeePlaylistEntity(
                    id: $0.id.uuidString,
                    name: $0.name,
                    subtitle: "Custom Playlist · \($0.tracks.count) tracks",
                    isLocalCustom: true
                )
            })
        }

        // 2. Apple Music Library playlists (when authorized)
        var loadedMusicKitPlaylists = false
        if MusicAuthorization.currentStatus == .authorized {
            var request = MusicLibraryRequest<Playlist>()
            request.sort(by: \.name, ascending: true)
            request.limit = 40
            if let response = try? await request.response() {
                loadedMusicKitPlaylists = true
                entities.append(contentsOf: response.items.map {
                    ToffeePlaylistEntity(
                        id: $0.id.rawValue,
                        name: $0.name,
                        subtitle: "Apple Music Library",
                        isLocalCustom: false
                    )
                })
            }
        }
        if !loadedMusicKitPlaylists && MediaLibraryBridge.currentAuthorizationState() == .authorized {
            entities.append(contentsOf: MediaLibraryBridge.fetchLibraryPlaylists(limit: 40).map {
                ToffeePlaylistEntity(
                    id: $0.id,
                    name: $0.name,
                    subtitle: "Music Library",
                    isLocalCustom: false
                )
            })
        }

        return entities
    }
}

struct OpenToffeePlayerIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Toffee Player"
    static var description = IntentDescription("Opens Toffee Player to your music library.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        return .result()
    }
}

struct PlayPlaylistIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "Play Playlist"
    static var description = IntentDescription("Plays a selected playlist in Toffee Player.")

    @Parameter(title: "Playlist")
    var playlist: ToffeePlaylistEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let handler = try PlaybackIntentBridge.shared.requireHandler()
        try await handler.playPlaylistFromIntent(id: playlist.id, isLocalCustom: playlist.isLocalCustom)
        return .result()
    }
}

/// Exposes Toffee Player actions to the iOS Shortcuts app, Siri, and
/// iPhone Action Button (`Settings → Action Button → Shortcut → Toffee Player`).
struct ToffeeShortcutsProvider: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TogglePlayPauseIntent(),
            phrases: [
                "Play or pause in \(.applicationName)",
                "Pause music in \(.applicationName)",
                "Resume music in \(.applicationName)"
            ],
            shortTitle: "Play or Pause",
            systemImageName: "playpause.fill"
        )

        AppShortcut(
            intent: NextTrackIntent(),
            phrases: [
                "Next track in \(.applicationName)",
                "Skip song in \(.applicationName)"
            ],
            shortTitle: "Next Track",
            systemImageName: "forward.fill"
        )

        AppShortcut(
            intent: PreviousTrackIntent(),
            phrases: [
                "Previous track in \(.applicationName)",
                "Go back in \(.applicationName)"
            ],
            shortTitle: "Previous Track",
            systemImageName: "backward.fill"
        )

        AppShortcut(
            intent: ToggleShuffleIntent(),
            phrases: [
                "Toggle shuffle in \(.applicationName)",
                "Shuffle music in \(.applicationName)"
            ],
            shortTitle: "Toggle Shuffle",
            systemImageName: "shuffle"
        )

        AppShortcut(
            intent: ToggleRepeatIntent(),
            phrases: [
                "Toggle repeat in \(.applicationName)",
                "Change repeat mode in \(.applicationName)"
            ],
            shortTitle: "Toggle Repeat",
            systemImageName: "repeat"
        )

        AppShortcut(
            intent: OpenToffeePlayerIntent(),
            phrases: [
                "Open \(.applicationName)"
            ],
            shortTitle: "Open Toffee Player",
            systemImageName: "opticaldisc.fill"
        )

        AppShortcut(
            intent: PlayPlaylistIntent(),
            phrases: [
                "Play \(\.$playlist) in \(.applicationName)",
                "Play playlist in \(.applicationName)"
            ],
            shortTitle: "Play Playlist",
            systemImageName: "music.note.list"
        )
    }
}

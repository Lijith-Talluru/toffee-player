import Foundation
import Observation

enum SearchScope: String, CaseIterable, Identifiable {
    case all = "All"
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case playlists = "Playlists"

    var id: String { rawValue }
}

@MainActor
@Observable
final class SearchViewModel {
    private let musicService: any MusicServicing
    private let playbackService: any PlaybackServicing
    private let authService: any AuthorizationServicing

    var query: String = ""
    var scope: SearchScope = .all
    var results: SearchResultsBundle = .empty
    var isSearching = false
    var errorMessage: String?

    private var activeSearchTask: Task<Void, Never>?

    init(
        musicService: any MusicServicing,
        playbackService: any PlaybackServicing,
        authService: any AuthorizationServicing
    ) {
        self.musicService = musicService
        self.playbackService = playbackService
        self.authService = authService
    }

    var authorizationState: MusicAuthorizationState {
        authService.authorizationState
    }

    var currentTrackID: String? {
        playbackService.snapshot.currentTrack?.id
    }

    var isPlaying: Bool {
        playbackService.snapshot.isPlaying
    }

    func updateQuery(_ newValue: String) {
        query = newValue
        activeSearchTask?.cancel()

        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = .empty
            isSearching = false
            return
        }

        activeSearchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await performSearch(for: trimmed)
        }
    }

    func performSearch(for term: String) async {
        guard authService.authorizationState == .authorized else { return }
        isSearching = true
        defer { isSearching = false }

        do {
            results = try await musicService.search(query: term, limit: 25)
        } catch {
            if !Task.isCancelled {
                errorMessage = error.localizedDescription
            }
        }
    }

    func playTrack(_ track: TrackItem) {
        Task {
            do {
                try await playbackService.play(track: track, in: results.songs)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func enqueueNext(_ track: TrackItem) {
        Task {
            do {
                try await playbackService.enqueueNext(track)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func enqueueLater(_ track: TrackItem) {
        Task {
            do {
                try await playbackService.enqueueLater(track)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func playAlbum(_ album: AlbumItem) {
        Task {
            do {
                try await playbackService.play(album: album, startingAt: 0)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func playPlaylist(_ playlist: PlaylistItem) {
        Task {
            do {
                try await playbackService.play(playlist: playlist, startingAt: 0)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func fetchTracks(for album: AlbumItem) async -> [TrackItem] {
        (try? await musicService.fetchTracks(for: album)) ?? []
    }

    func fetchDetail(for artist: ArtistItem) async -> ArtistDetailResult {
        (try? await musicService.fetchDetail(for: artist)) ?? ArtistDetailResult(popularTracks: [], albums: [])
    }
}

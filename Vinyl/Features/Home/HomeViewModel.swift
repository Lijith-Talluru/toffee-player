import Foundation
import Observation

@MainActor
@Observable
final class HomeViewModel {
    private let musicService: any MusicServicing
    private let playbackService: any PlaybackServicing
    private let authService: any AuthorizationServicing

    var recentlyPlayed: [TrackItem] = []
    var recentlyAddedAlbums: [AlbumItem] = []
    var favouriteSongs: [TrackItem] = []
    var favouriteAlbums: [AlbumItem] = []
    var libraryPlaylists: [PlaylistItem] = []
    var isLoading = false
    var errorMessage: String?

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

    var currentPlayback: PlaybackStateSnapshot {
        playbackService.snapshot
    }

    func loadDashboard() async {
        await authService.refreshStatus()
        guard authService.authorizationState == .authorized else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            async let recentTracksTask = musicService.fetchRecentlyPlayed()
            async let recentAlbumsTask = musicService.fetchRecentlyAddedAlbums()
            async let songsTask = musicService.fetchLibrarySongs(limit: 16)
            async let albumsTask = musicService.fetchLibraryAlbums(limit: 16)
            async let playlistsTask = musicService.fetchLibraryPlaylists(limit: 16)

            let (recentTracks, recentAlbums, songs, albums, playlists) = try await (
                recentTracksTask,
                recentAlbumsTask,
                songsTask,
                albumsTask,
                playlistsTask
            )

            self.recentlyPlayed = recentTracks
            self.recentlyAddedAlbums = recentAlbums
            self.favouriteSongs = Array(songs.prefix(10))
            self.favouriteAlbums = Array(albums.prefix(10))
            self.libraryPlaylists = playlists
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    func requestAuthorization() {
        Task {
            let status = await authService.requestAuthorization()
            if status == .authorized {
                await loadDashboard()
            }
        }
    }

    func playTrack(_ track: TrackItem, within tracks: [TrackItem]) {
        Task {
            do {
                try await playbackService.play(track: track, in: tracks)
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

    func togglePlayPause() {
        Task {
            do {
                try await playbackService.togglePlayPause()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func fetchTracks(for album: AlbumItem) async -> [TrackItem] {
        do {
            return try await musicService.fetchTracks(for: album)
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }
}

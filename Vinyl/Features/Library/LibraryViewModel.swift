import Foundation
import Observation

enum LibrarySection: String, CaseIterable, Identifiable {
    case albums = "Albums"
    case artists = "Artists"
    case songs = "Songs"
    case playlists = "Playlists"

    var id: String { rawValue }
}

enum AlbumsLayoutMode: String, CaseIterable {
    case grid
    case list
}

@MainActor
@Observable
final class LibraryViewModel {
    private let musicService: any MusicServicing
    private let playbackService: any PlaybackServicing
    private let authService: any AuthorizationServicing

    var selectedSection: LibrarySection = .albums
    var albumsLayout: AlbumsLayoutMode = .grid
    var filterText: String = ""
    var songs: [TrackItem] = []
    var albums: [AlbumItem] = []
    var artists: [ArtistItem] = []
    var playlists: [PlaylistItem] = []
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

    var currentTrackID: String? {
        playbackService.snapshot.currentTrack?.id
    }

    var isPlaying: Bool {
        playbackService.snapshot.isPlaying
    }

    var filteredSongs: [TrackItem] {
        guard !filterText.isEmpty else { return songs }
        return songs.filter {
            $0.title.localizedCaseInsensitiveContains(filterText)
                || $0.artistName.localizedCaseInsensitiveContains(filterText)
        }
    }

    var filteredAlbums: [AlbumItem] {
        guard !filterText.isEmpty else { return albums }
        return albums.filter {
            $0.title.localizedCaseInsensitiveContains(filterText)
                || $0.artistName.localizedCaseInsensitiveContains(filterText)
        }
    }

    var filteredArtists: [ArtistItem] {
        guard !filterText.isEmpty else { return artists }
        return artists.filter { $0.name.localizedCaseInsensitiveContains(filterText) }
    }

    var filteredPlaylists: [PlaylistItem] {
        guard !filterText.isEmpty else { return playlists }
        return playlists.filter { $0.name.localizedCaseInsensitiveContains(filterText) }
    }

    func loadLibrary() async {
        await authService.refreshStatus()
        guard authService.authorizationState == .authorized else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            async let songsTask = musicService.fetchLibrarySongs(limit: 200)
            async let albumsTask = musicService.fetchLibraryAlbums(limit: 120)
            async let artistsTask = musicService.fetchLibraryArtists(limit: 120)
            async let playlistsTask = musicService.fetchLibraryPlaylists(limit: 100)

            let (s, a, ar, p) = try await (songsTask, albumsTask, artistsTask, playlistsTask)
            self.songs = s
            self.albums = a
            self.artists = ar
            self.playlists = p
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func requestAuthorization() {
        Task {
            let status = await authService.requestAuthorization()
            if status == .authorized {
                await loadLibrary()
            }
        }
    }

    func playTrack(_ track: TrackItem, in list: [TrackItem]) {
        Task {
            do {
                try await playbackService.play(track: track, in: list)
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

    func playAlbum(_ album: AlbumItem, startingAt index: Int = 0) {
        Task {
            do {
                try await playbackService.play(album: album, startingAt: index)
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
        do {
            return try await musicService.fetchTracks(for: album)
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    func fetchDetail(for artist: ArtistItem) async -> ArtistDetailResult {
        do {
            return try await musicService.fetchDetail(for: artist)
        } catch {
            errorMessage = error.localizedDescription
            return ArtistDetailResult(popularTracks: [], albums: [])
        }
    }
}

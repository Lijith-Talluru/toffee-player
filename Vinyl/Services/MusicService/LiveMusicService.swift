import Foundation
import MusicKit

/// Live MusicKit implementation querying the user's Apple Music library,
/// recently played history, and catalog/library search.
@MainActor
final class LiveMusicService: MusicServicing {
    func fetchRecentlyPlayed() async throws -> [TrackItem] {
        try ensureAuthorized()
        var request = MusicRecentlyPlayedRequest<Song>()
        request.limit = 20
        let response = try await request.response()
        return response.items.map(TrackItem.init(song:))
    }

    func fetchRecentlyAddedAlbums() async throws -> [AlbumItem] {
        try ensureAuthorized()
        var request = MusicLibraryRequest<Album>()
        request.sort(by: \.libraryAddedDate, ascending: false)
        request.limit = 20
        let response = try await request.response()
        return response.items.map(AlbumItem.init(album:))
    }

    func fetchLibrarySongs(limit: Int) async throws -> [TrackItem] {
        try ensureAuthorized()
        var request = MusicLibraryRequest<Song>()
        request.sort(by: \.title, ascending: true)
        request.limit = limit
        let response = try await request.response()
        return response.items.map(TrackItem.init(song:))
    }

    func fetchLibraryAlbums(limit: Int) async throws -> [AlbumItem] {
        try ensureAuthorized()
        var request = MusicLibraryRequest<Album>()
        request.sort(by: \.title, ascending: true)
        request.limit = limit
        let response = try await request.response()
        return response.items.map(AlbumItem.init(album:))
    }

    func fetchLibraryArtists(limit: Int) async throws -> [ArtistItem] {
        try ensureAuthorized()
        var request = MusicLibraryRequest<Artist>()
        request.sort(by: \.name, ascending: true)
        request.limit = limit
        let response = try await request.response()
        return response.items.map(ArtistItem.init(artist:))
    }

    func fetchLibraryPlaylists(limit: Int) async throws -> [PlaylistItem] {
        try ensureAuthorized()
        var request = MusicLibraryRequest<Playlist>()
        request.sort(by: \.name, ascending: true)
        request.limit = limit
        let response = try await request.response()
        return response.items.map(PlaylistItem.init(playlist:))
    }

    func fetchTracks(for album: AlbumItem) async throws -> [TrackItem] {
        try ensureAuthorized()
        guard let mkAlbum = album.album else { return [] }
        let detailed = try await mkAlbum.with([.tracks])
        return detailed.tracks?.map(TrackItem.init(track:)) ?? []
    }

    func fetchTracks(for playlist: PlaylistItem) async throws -> [TrackItem] {
        try ensureAuthorized()
        guard let mkPlaylist = playlist.playlist else { return [] }
        let detailed = try await mkPlaylist.with([.tracks])
        return detailed.tracks?.map(TrackItem.init(track:)) ?? []
    }

    func fetchDetail(for artist: ArtistItem) async throws -> ArtistDetailResult {
        try ensureAuthorized()

        if let mkArtist = artist.artist,
           let detailed = try? await mkArtist.with([.albums, .topSongs]) {
            let topSongs = detailed.topSongs?.map(TrackItem.init(song:)) ?? []
            let albums = detailed.albums?.map(AlbumItem.init(album:)) ?? []
            if !topSongs.isEmpty || !albums.isEmpty {
                return ArtistDetailResult(popularTracks: topSongs, albums: albums)
            }
        }

        // Library fallback when an Artist instance lacks catalog relationships
        async let songsTask = fetchLibrarySongs(limit: 200)
        async let albumsTask = fetchLibraryAlbums(limit: 200)
        let (allSongs, allAlbums) = try await (songsTask, albumsTask)

        let matchingSongs = allSongs.filter { $0.artistName.localizedCaseInsensitiveContains(artist.name) }
        let matchingAlbums = allAlbums.filter { $0.artistName.localizedCaseInsensitiveContains(artist.name) }
        return ArtistDetailResult(popularTracks: matchingSongs, albums: matchingAlbums)
    }

    func search(query: String, limit: Int) async throws -> SearchResultsBundle {
        try ensureAuthorized()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        // Always search user's library (includes existing library playlists & personal library items).
        var libraryRequest = MusicLibrarySearchRequest(
            term: trimmed,
            types: [Song.self, Album.self, Artist.self, Playlist.self]
        )
        libraryRequest.limit = limit

        // Also search the Apple Music catalog; if catalog search fails (e.g., offline or limited entitlement),
        // fall back cleanly to library results rather than failing the entire search.
        var catalogRequest = MusicCatalogSearchRequest(
            term: trimmed,
            types: [Song.self, Album.self, Artist.self, Playlist.self]
        )
        catalogRequest.limit = limit

        let libraryResponse = try? await libraryRequest.response()
        let catalogResponse = try? await catalogRequest.response()

        if libraryResponse == nil && catalogResponse == nil {
            // Re-run primary catalog request to surface the real MusicKit error clearly.
            _ = try await catalogRequest.response()
        }

        let songs = deduplicated(
            (libraryResponse?.songs.map(TrackItem.init(song:)) ?? [])
                + (catalogResponse?.songs.map(TrackItem.init(song:)) ?? [])
        )
        let albums = deduplicated(
            (libraryResponse?.albums.map(AlbumItem.init(album:)) ?? [])
                + (catalogResponse?.albums.map(AlbumItem.init(album:)) ?? [])
        )
        let artists = deduplicated(
            (libraryResponse?.artists.map(ArtistItem.init(artist:)) ?? [])
                + (catalogResponse?.artists.map(ArtistItem.init(artist:)) ?? [])
        )
        let playlists = deduplicated(
            (libraryResponse?.playlists.map(PlaylistItem.init(playlist:)) ?? [])
                + (catalogResponse?.playlists.map(PlaylistItem.init(playlist:)) ?? [])
        )

        return SearchResultsBundle(
            songs: songs,
            albums: albums,
            artists: artists,
            playlists: playlists
        )
    }

    private func ensureAuthorized() throws {
        guard MusicAuthorization.currentStatus == .authorized else {
            throw MusicServiceError.unauthorized
        }
    }

    private func deduplicated<T: Identifiable>(_ items: [T]) -> [T] where T.ID: Hashable {
        var seen = Set<T.ID>()
        var result: [T] = []
        for item in items where seen.insert(item.id).inserted {
            result.append(item)
        }
        return result
    }
}

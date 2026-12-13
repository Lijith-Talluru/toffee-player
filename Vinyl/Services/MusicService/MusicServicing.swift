import Foundation

struct LibraryCatalogSnapshot: Sendable {
    let songs: [TrackItem]
    let albums: [AlbumItem]
    let artists: [ArtistItem]
    let playlists: [PlaylistItem]
}

struct ArtistDetailResult: Sendable {
    let popularTracks: [TrackItem]
    let albums: [AlbumItem]
}

struct SearchResultsBundle: Sendable {
    let songs: [TrackItem]
    let albums: [AlbumItem]
    let artists: [ArtistItem]
    let playlists: [PlaylistItem]

    static let empty = SearchResultsBundle(songs: [], albums: [], artists: [], playlists: [])

    var isEmpty: Bool {
        songs.isEmpty && albums.isEmpty && artists.isEmpty && playlists.isEmpty
    }
}

@MainActor
protocol MusicServicing: AnyObject, Sendable {
    func fetchRecentlyPlayed() async throws -> [TrackItem]
    func fetchRecentlyAddedAlbums() async throws -> [AlbumItem]
    func fetchLibrarySongs(limit: Int) async throws -> [TrackItem]
    func fetchLibraryAlbums(limit: Int) async throws -> [AlbumItem]
    func fetchLibraryArtists(limit: Int) async throws -> [ArtistItem]
    func fetchLibraryPlaylists(limit: Int) async throws -> [PlaylistItem]
    func fetchTracks(for album: AlbumItem) async throws -> [TrackItem]
    func fetchTracks(for playlist: PlaylistItem) async throws -> [TrackItem]
    func fetchDetail(for artist: ArtistItem) async throws -> ArtistDetailResult
    func search(query: String, limit: Int) async throws -> SearchResultsBundle
}

import Foundation
import MediaPlayer
import MusicKit

/// Offline-first music library service backed by `OfflineMusicLibrary`
/// (`Documents/OfflineMusic` + SwiftData), optionally merging authorized on-device
/// `MPMediaLibrary` tracks without triggering Apple Music developer-token errors.
@MainActor
final class LiveMusicService: MusicServicing {
    private func prepareOfflineStore() async {
        OfflineMusicLibrary.shared.seedFavoritePlaylistsIfNeeded()
        await OfflineMusicLibrary.shared.importBundledHindiCollectionIfNeeded()
        _ = await OfflineMusicLibrary.shared.scanDocumentsFolder()
    }

    func fetchRecentlyPlayed() async throws -> [TrackItem] {
        await prepareOfflineStore()
        let offline = OfflineMusicLibrary.shared.fetchRecentlyPlayed(limit: 20)
        if !offline.isEmpty || MPMediaLibrary.authorizationStatus() != .authorized {
            return offline
        }
        return MediaLibraryBridge.fetchRecentlyPlayed()
    }

    func fetchRecentlyAddedAlbums() async throws -> [AlbumItem] {
        await prepareOfflineStore()
        var albums = OfflineMusicLibrary.shared.fetchRecentlyAddedAlbums(limit: 20)
        if MPMediaLibrary.authorizationStatus() == .authorized {
            albums.append(contentsOf: MediaLibraryBridge.fetchRecentlyAddedAlbums())
        }
        return deduplicated(albums)
    }

    func fetchLibrarySongs(limit: Int) async throws -> [TrackItem] {
        await prepareOfflineStore()
        var songs = OfflineMusicLibrary.shared.fetchPlayableTracks()
        if MPMediaLibrary.authorizationStatus() == .authorized {
            songs.append(contentsOf: MediaLibraryBridge.fetchLibrarySongs(limit: limit))
        }
        return Array(deduplicated(songs).prefix(limit))
    }

    func fetchLibraryAlbums(limit: Int) async throws -> [AlbumItem] {
        await prepareOfflineStore()
        var albums = OfflineMusicLibrary.shared.fetchLibraryAlbums(limit: limit)
        if MPMediaLibrary.authorizationStatus() == .authorized {
            albums.append(contentsOf: MediaLibraryBridge.fetchLibraryAlbums(limit: limit))
        }
        return Array(deduplicated(albums).prefix(limit))
    }

    func fetchLibraryArtists(limit: Int) async throws -> [ArtistItem] {
        await prepareOfflineStore()
        var artists = OfflineMusicLibrary.shared.fetchLibraryArtists(limit: limit)
        if MPMediaLibrary.authorizationStatus() == .authorized {
            artists.append(contentsOf: MediaLibraryBridge.fetchLibraryArtists(limit: limit))
        }
        return Array(deduplicated(artists).prefix(limit))
    }

    func fetchLibraryPlaylists(limit: Int) async throws -> [PlaylistItem] {
        // Playlists are managed locally in SwiftData (`Hindi`, `Gods`, and user mixes)
        []
    }

    func fetchTracks(for album: AlbumItem) async throws -> [TrackItem] {
        if album.id.hasPrefix("offline-album:") {
            return OfflineMusicLibrary.shared.fetchTracks(for: album)
        }
        if let mkAlbum = album.album {
            let detailed = try await mkAlbum.with([.tracks])
            return detailed.tracks?.map(TrackItem.init(track:)) ?? []
        }
        return MediaLibraryBridge.fetchTracks(for: album)
    }

    func fetchTracks(for playlist: PlaylistItem) async throws -> [TrackItem] {
        if let mkPlaylist = playlist.playlist {
            let detailed = try await mkPlaylist.with([.tracks])
            return detailed.tracks?.map(TrackItem.init(track:)) ?? []
        }
        return MediaLibraryBridge.fetchTracks(for: playlist)
    }

    func fetchDetail(for artist: ArtistItem) async throws -> ArtistDetailResult {
        if artist.id.hasPrefix("offline-artist:") {
            return OfflineMusicLibrary.shared.fetchDetail(for: artist)
        }
        if let mkArtist = artist.artist,
           let detailed = try? await mkArtist.with([.albums, .topSongs]) {
            let topSongs = detailed.topSongs?.map(TrackItem.init(song:)) ?? []
            let albums = detailed.albums?.map(AlbumItem.init(album:)) ?? []
            if !topSongs.isEmpty || !albums.isEmpty {
                return ArtistDetailResult(popularTracks: topSongs, albums: albums)
            }
        }
        if artist.mediaPersistentID != nil && MPMediaLibrary.authorizationStatus() == .authorized {
            return MediaLibraryBridge.fetchDetail(for: artist)
        }
        async let songsTask = fetchLibrarySongs(limit: 200)
        async let albumsTask = fetchLibraryAlbums(limit: 200)
        let (allSongs, allAlbums) = try await (songsTask, albumsTask)

        let matchingSongs = allSongs.filter { $0.artistName.localizedCaseInsensitiveContains(artist.name) }
        let matchingAlbums = allAlbums.filter { $0.artistName.localizedCaseInsensitiveContains(artist.name) }
        return ArtistDetailResult(popularTracks: matchingSongs, albums: matchingAlbums)
    }

    func search(query: String, limit: Int) async throws -> SearchResultsBundle {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let offlineBundle = OfflineMusicLibrary.shared.search(query: trimmed, limit: limit)
        if MPMediaLibrary.authorizationStatus() == .authorized {
            let mediaBundle = MediaLibraryBridge.search(query: trimmed, limit: limit)
            return SearchResultsBundle(
                songs: Array(deduplicated(offlineBundle.songs + mediaBundle.songs).prefix(limit)),
                albums: Array(deduplicated(offlineBundle.albums + mediaBundle.albums).prefix(limit)),
                artists: Array(deduplicated(offlineBundle.artists + mediaBundle.artists).prefix(limit)),
                playlists: Array(deduplicated(offlineBundle.playlists + mediaBundle.playlists).prefix(limit))
            )
        }
        return offlineBundle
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

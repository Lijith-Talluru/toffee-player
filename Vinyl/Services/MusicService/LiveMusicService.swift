import Foundation
import MediaPlayer
import MusicKit

/// Live music library service supporting MusicKit (Full Capabilities) with automatic
/// fallback to Apple's official `MediaPlayer` (`MPMediaQuery`) on Free Personal Team builds.
@MainActor
final class LiveMusicService: MusicServicing {
    func fetchRecentlyPlayed() async throws -> [TrackItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicRecentlyPlayedRequest<Song>()
                request.limit = 20
                let response = try await request.response()
                return response.items.map(TrackItem.init(song:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchRecentlyPlayed()
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchRecentlyPlayed()
    }

    func fetchRecentlyAddedAlbums() async throws -> [AlbumItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicLibraryRequest<Album>()
                request.sort(by: \.libraryAddedDate, ascending: false)
                request.limit = 20
                let response = try await request.response()
                return response.items.map(AlbumItem.init(album:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchRecentlyAddedAlbums()
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchRecentlyAddedAlbums()
    }

    func fetchLibrarySongs(limit: Int) async throws -> [TrackItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicLibraryRequest<Song>()
                request.sort(by: \.title, ascending: true)
                request.limit = limit
                let response = try await request.response()
                return response.items.map(TrackItem.init(song:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchLibrarySongs(limit: limit)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchLibrarySongs(limit: limit)
    }

    func fetchLibraryAlbums(limit: Int) async throws -> [AlbumItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicLibraryRequest<Album>()
                request.sort(by: \.title, ascending: true)
                request.limit = limit
                let response = try await request.response()
                return response.items.map(AlbumItem.init(album:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchLibraryAlbums(limit: limit)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchLibraryAlbums(limit: limit)
    }

    func fetchLibraryArtists(limit: Int) async throws -> [ArtistItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicLibraryRequest<Artist>()
                request.sort(by: \.name, ascending: true)
                request.limit = limit
                let response = try await request.response()
                return response.items.map(ArtistItem.init(artist:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchLibraryArtists(limit: limit)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchLibraryArtists(limit: limit)
    }

    func fetchLibraryPlaylists(limit: Int) async throws -> [PlaylistItem] {
        try ensureAuthorized()
        if MusicAuthorization.currentStatus == .authorized {
            do {
                var request = MusicLibraryRequest<Playlist>()
                request.sort(by: \.name, ascending: true)
                request.limit = limit
                let response = try await request.response()
                return response.items.map(PlaylistItem.init(playlist:))
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchLibraryPlaylists(limit: limit)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchLibraryPlaylists(limit: limit)
    }

    func fetchTracks(for album: AlbumItem) async throws -> [TrackItem] {
        try ensureAuthorized()
        if let mkAlbum = album.album {
            do {
                let detailed = try await mkAlbum.with([.tracks])
                return detailed.tracks?.map(TrackItem.init(track:)) ?? []
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchTracks(for: album)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchTracks(for: album)
    }

    func fetchTracks(for playlist: PlaylistItem) async throws -> [TrackItem] {
        try ensureAuthorized()
        if let mkPlaylist = playlist.playlist {
            do {
                let detailed = try await mkPlaylist.with([.tracks])
                return detailed.tracks?.map(TrackItem.init(track:)) ?? []
            } catch {
                if MPMediaLibrary.authorizationStatus() == .authorized {
                    return MediaLibraryBridge.fetchTracks(for: playlist)
                }
                throw error
            }
        }
        return MediaLibraryBridge.fetchTracks(for: playlist)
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

        if artist.mediaPersistentID != nil && MPMediaLibrary.authorizationStatus() == .authorized {
            return MediaLibraryBridge.fetchDetail(for: artist)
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

        if MusicAuthorization.currentStatus == .authorized {
            var libraryRequest = MusicLibrarySearchRequest(
                term: trimmed,
                types: [Song.self, Album.self, Artist.self, Playlist.self]
            )
            libraryRequest.limit = limit

            var catalogRequest = MusicCatalogSearchRequest(
                term: trimmed,
                types: [Song.self, Album.self, Artist.self, Playlist.self]
            )
            catalogRequest.limit = limit

            let libraryResponse = try? await libraryRequest.response()
            let catalogResponse = try? await catalogRequest.response()

            if libraryResponse != nil || catalogResponse != nil {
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
        }

        if MPMediaLibrary.authorizationStatus() == .authorized {
            return MediaLibraryBridge.search(query: trimmed, limit: limit)
        }

        throw MusicServiceError.unauthorized
    }

    private func ensureAuthorized() throws {
        guard MusicAuthorization.currentStatus == .authorized
            || MPMediaLibrary.authorizationStatus() == .authorized else {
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

import Foundation
import MediaPlayer
import UIKit

/// Official `MediaPlayer` fallback for Free Apple Personal Team builds where MusicKit
/// developer token provisioning is restricted by Apple's portal requirements.
/// Never reads raw files or bypasses FairPlay DRM; queries library metadata & artwork
/// and plays strictly through `MPMusicPlayerController`.
enum MediaLibraryBridge {
    @MainActor
    static func currentAuthorizationState() -> MusicAuthorizationState {
        mapStatus(MPMediaLibrary.authorizationStatus())
    }

    static func requestAuthorization() async -> MusicAuthorizationState {
        await withCheckedContinuation { continuation in
            MPMediaLibrary.requestAuthorization { status in
                continuation.resume(returning: mapStatus(status))
            }
        }
    }

    @MainActor
    static func ensureAuthorized() async -> Bool {
        let status = MPMediaLibrary.authorizationStatus()
        if status == .authorized { return true }
        if status == .notDetermined {
            return await requestAuthorization() == .authorized
        }
        return false
    }

    private static func mapStatus(_ status: MPMediaLibraryAuthorizationStatus) -> MusicAuthorizationState {
        switch status {
        case .notDetermined: return .notDetermined
        case .authorized: return .authorized
        case .denied: return .denied
        case .restricted: return .restricted
        @unknown default: return .denied
        }
    }

    static func fetchRecentlyPlayed(limit: Int = 20) -> [TrackItem] {
        let items = MPMediaQuery.songs().items ?? []
        let played = items.filter { $0.lastPlayedDate != nil }
            .sorted { ($0.lastPlayedDate ?? .distantPast) > ($1.lastPlayedDate ?? .distantPast) }
        let source = played.isEmpty
            ? items.sorted { $0.dateAdded > $1.dateAdded }
            : played
        return Array(source.prefix(limit)).map(trackItem(from:))
    }

    static func fetchRecentlyAddedAlbums(limit: Int = 20) -> [AlbumItem] {
        let collections = MPMediaQuery.albums().collections ?? []
        let sorted = collections.sorted {
            ($0.representativeItem?.dateAdded ?? .distantPast) > ($1.representativeItem?.dateAdded ?? .distantPast)
        }
        return Array(sorted.prefix(limit)).compactMap(albumItem(from:))
    }

    static func fetchLibrarySongs(limit: Int) -> [TrackItem] {
        let items = (MPMediaQuery.songs().items ?? [])
            .sorted { ($0.title ?? "").localizedCaseInsensitiveCompare($1.title ?? "") == .orderedAscending }
        return Array(items.prefix(limit)).map(trackItem(from:))
    }

    static func fetchLibraryAlbums(limit: Int) -> [AlbumItem] {
        let collections = (MPMediaQuery.albums().collections ?? [])
            .sorted {
                ($0.representativeItem?.albumTitle ?? "").localizedCaseInsensitiveCompare($1.representativeItem?.albumTitle ?? "") == .orderedAscending
            }
        return Array(collections.prefix(limit)).compactMap(albumItem(from:))
    }

    static func fetchLibraryArtists(limit: Int) -> [ArtistItem] {
        let collections = (MPMediaQuery.artists().collections ?? [])
            .sorted {
                ($0.representativeItem?.artist ?? "").localizedCaseInsensitiveCompare($1.representativeItem?.artist ?? "") == .orderedAscending
            }
        return Array(collections.prefix(limit)).compactMap(artistItem(from:))
    }

    static func fetchLibraryPlaylists(limit: Int) -> [PlaylistItem] {
        let collections = (MPMediaQuery.playlists().collections ?? [])
            .compactMap { $0 as? MPMediaPlaylist }
            .sorted { ($0.name ?? "").localizedCaseInsensitiveCompare($1.name ?? "") == .orderedAscending }
        return Array(collections.prefix(limit)).map(playlistItem(from:))
    }

    static func fetchTracks(for album: AlbumItem) -> [TrackItem] {
        let query = MPMediaQuery.songs()
        if let persistentID = album.mediaPersistentID {
            query.addFilterPredicate(
                MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaItemPropertyAlbumPersistentID)
            )
        } else {
            query.addFilterPredicate(
                MPMediaPropertyPredicate(value: album.title, forProperty: MPMediaItemPropertyAlbumTitle)
            )
        }
        let items = (query.items ?? []).sorted {
            if $0.discNumber != $1.discNumber { return $0.discNumber < $1.discNumber }
            return $0.albumTrackNumber < $1.albumTrackNumber
        }
        return items.map(trackItem(from:))
    }

    static func fetchTracks(for playlist: PlaylistItem) -> [TrackItem] {
        let query = MPMediaQuery.playlists()
        if let persistentID = playlist.mediaPersistentID {
            query.addFilterPredicate(
                MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaPlaylistPropertyPersistentID)
            )
        }
        guard let matched = (query.collections ?? []).first else { return [] }
        return matched.items.map(trackItem(from:))
    }

    static func fetchDetail(for artist: ArtistItem) -> ArtistDetailResult {
        let songQuery = MPMediaQuery.songs()
        let albumQuery = MPMediaQuery.albums()
        if let persistentID = artist.mediaPersistentID {
            let predicate = MPMediaPropertyPredicate(
                value: NSNumber(value: persistentID),
                forProperty: MPMediaItemPropertyArtistPersistentID
            )
            songQuery.addFilterPredicate(predicate)
            albumQuery.addFilterPredicate(predicate)
        } else {
            let predicate = MPMediaPropertyPredicate(
                value: artist.name,
                forProperty: MPMediaItemPropertyArtist
            )
            songQuery.addFilterPredicate(predicate)
            albumQuery.addFilterPredicate(predicate)
        }
        let tracks = (songQuery.items ?? []).prefix(25).map(trackItem(from:))
        let albums = (albumQuery.collections ?? []).compactMap(albumItem(from:))
        return ArtistDetailResult(popularTracks: tracks, albums: albums)
    }

    static func search(query: String, limit: Int) -> SearchResultsBundle {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let songs = (MPMediaQuery.songs().items ?? [])
            .filter {
                ($0.title ?? "").localizedCaseInsensitiveContains(trimmed)
                    || ($0.artist ?? "").localizedCaseInsensitiveContains(trimmed)
                    || ($0.albumTitle ?? "").localizedCaseInsensitiveContains(trimmed)
            }
            .prefix(limit)
            .map(trackItem(from:))

        let albums = (MPMediaQuery.albums().collections ?? [])
            .compactMap(albumItem(from:))
            .filter {
                $0.title.localizedCaseInsensitiveContains(trimmed)
                    || $0.artistName.localizedCaseInsensitiveContains(trimmed)
            }
            .prefix(limit)

        let artists = (MPMediaQuery.artists().collections ?? [])
            .compactMap(artistItem(from:))
            .filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            .prefix(limit)

        let playlists = (MPMediaQuery.playlists().collections ?? [])
            .compactMap { $0 as? MPMediaPlaylist }
            .map(playlistItem(from:))
            .filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            .prefix(limit)

        return SearchResultsBundle(
            songs: Array(songs),
            albums: Array(albums),
            artists: Array(artists),
            playlists: Array(playlists)
        )
    }

    static func mediaItem(for persistentID: UInt64) -> MPMediaItem? {
        let query = MPMediaQuery.songs()
        query.addFilterPredicate(
            MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaItemPropertyPersistentID)
        )
        return query.items?.first
    }

    static func artworkImage(forMediaItemID persistentID: UInt64, size: CGSize) -> UIImage? {
        if let item = mediaItem(for: persistentID),
           let image = item.artwork?.image(at: size) {
            return image
        }
        let albumQuery = MPMediaQuery.albums()
        albumQuery.addFilterPredicate(
            MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaItemPropertyAlbumPersistentID)
        )
        if let item = albumQuery.items?.first,
           let image = item.artwork?.image(at: size) {
            return image
        }
        let playlistQuery = MPMediaQuery.playlists()
        playlistQuery.addFilterPredicate(
            MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaPlaylistPropertyPersistentID)
        )
        if let item = playlistQuery.collections?.first?.representativeItem,
           let image = item.artwork?.image(at: size) {
            return image
        }
        let artistQuery = MPMediaQuery.artists()
        artistQuery.addFilterPredicate(
            MPMediaPropertyPredicate(value: NSNumber(value: persistentID), forProperty: MPMediaItemPropertyArtistPersistentID)
        )
        if let item = artistQuery.collections?.first?.representativeItem,
           let image = item.artwork?.image(at: size) {
            return image
        }
        return nil
    }

    static func trackItem(from item: MPMediaItem) -> TrackItem {
        TrackItem(
            id: "mp-\(item.persistentID)",
            title: item.title ?? "Untitled Track",
            artistName: item.artist ?? item.albumArtist ?? "Unknown Artist",
            albumTitle: item.albumTitle,
            duration: item.playbackDuration,
            artwork: nil,
            mediaPersistentID: item.persistentID,
            isPlayable: true
        )
    }

    private static func albumItem(from collection: MPMediaItemCollection) -> AlbumItem? {
        guard let rep = collection.representativeItem else { return nil }
        let title = rep.albumTitle ?? "Untitled Album"
        return AlbumItem(
            id: "mp-album-\(rep.albumPersistentID)",
            title: title,
            artistName: rep.albumArtist ?? rep.artist ?? "Unknown Artist",
            trackCount: max(rep.albumTrackCount, collection.count),
            releaseDate: rep.releaseDate,
            artwork: nil,
            mediaPersistentID: rep.albumPersistentID
        )
    }

    private static func artistItem(from collection: MPMediaItemCollection) -> ArtistItem? {
        guard let rep = collection.representativeItem else { return nil }
        let name = rep.artist ?? rep.albumArtist ?? "Unknown Artist"
        return ArtistItem(
            id: "mp-artist-\(rep.artistPersistentID)",
            name: name,
            artwork: nil,
            mediaPersistentID: rep.artistPersistentID
        )
    }

    private static func playlistItem(from playlist: MPMediaPlaylist) -> PlaylistItem {
        PlaylistItem(
            id: "mp-pl-\(playlist.persistentID)",
            name: playlist.name ?? "Untitled Playlist",
            descriptionText: playlist.descriptionText,
            source: .appleMusicLibrary,
            isEditable: false,
            artwork: nil,
            mediaPersistentID: playlist.persistentID
        )
    }
}

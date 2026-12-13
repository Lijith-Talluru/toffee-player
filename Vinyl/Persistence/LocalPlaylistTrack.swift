import Foundation
import SwiftData

/// Ordered track entry inside a `LocalPlaylist`.
@Model
final class LocalPlaylistTrack {
    @Attribute(.unique) var id: UUID
    var musicItemID: String
    var title: String
    var artistName: String
    var albumTitle: String?
    var duration: TimeInterval
    var artworkURLString: String?
    var localAudioFileName: String?
    var localArtworkFileName: String?
    var sortOrder: Int
    var addedAt: Date

    var playlist: LocalPlaylist?

    init(
        id: UUID = UUID(),
        musicItemID: String,
        title: String,
        artistName: String,
        albumTitle: String? = nil,
        duration: TimeInterval = 0,
        artworkURLString: String? = nil,
        localAudioFileName: String? = nil,
        localArtworkFileName: String? = nil,
        sortOrder: Int,
        addedAt: Date = .now,
        playlist: LocalPlaylist? = nil
    ) {
        self.id = id
        self.musicItemID = musicItemID
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.duration = duration
        self.artworkURLString = artworkURLString
        self.localAudioFileName = localAudioFileName
        self.localArtworkFileName = localArtworkFileName
        self.sortOrder = sortOrder
        self.addedAt = addedAt
        self.playlist = playlist
    }

    @MainActor
    func toTrackItem() -> TrackItem {
        let resolvedOffline = OfflineMusicLibrary.resolvePlaybackMetadata(
            forTrackID: musicItemID,
            fallbackAudioFileName: localAudioFileName,
            fallbackArtworkFileName: localArtworkFileName,
            in: modelContext
        )
        let isOfflineTrackID = musicItemID.hasPrefix("offline:")
        return TrackItem(
            id: musicItemID,
            title: title,
            artistName: artistName,
            albumTitle: albumTitle,
            duration: resolvedOffline.duration > 0 ? resolvedOffline.duration : duration,
            artwork: nil,
            localAudioFileName: resolvedOffline.audioFileName,
            localArtworkFileName: resolvedOffline.artworkFileName,
            song: nil,
            isPlayable: isOfflineTrackID ? (resolvedOffline.audioFileName != nil) : true
        )
    }
}

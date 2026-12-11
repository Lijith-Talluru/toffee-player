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
        self.sortOrder = sortOrder
        self.addedAt = addedAt
        self.playlist = playlist
    }

    func toTrackItem() -> TrackItem {
        TrackItem(
            id: musicItemID,
            title: title,
            artistName: artistName,
            albumTitle: albumTitle,
            duration: duration,
            artwork: nil,
            song: nil,
            isPlayable: true
        )
    }
}

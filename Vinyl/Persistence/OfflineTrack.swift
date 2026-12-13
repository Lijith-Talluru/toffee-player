import Foundation
import SwiftData

/// Locally stored offline audio track (imported from Files/Finder/AirDrop or downloaded from a direct audio URL)
/// or an unlinked tracklist entry waiting for a matching local audio file.
@Model
final class OfflineTrack {
    @Attribute(.unique) var id: UUID
    @Attribute(.unique) var trackKey: String
    var title: String
    var artistName: String
    var albumTitle: String?
    var duration: TimeInterval
    /// File name stored inside `Documents/OfflineMusic/`. Empty when added as an unlinked wishlist track.
    var fileName: String
    /// Downsampled JPEG artwork stored inside `Documents/OfflineMusicArtwork/`.
    var artworkFileName: String?
    var sourceURLString: String?
    var addedAt: Date
    var lastPlayedAt: Date?
    var playCount: Int
    var isFavourite: Bool

    init(
        id: UUID = UUID(),
        trackKey: String? = nil,
        title: String,
        artistName: String,
        albumTitle: String? = nil,
        duration: TimeInterval = 0,
        fileName: String,
        artworkFileName: String? = nil,
        sourceURLString: String? = nil,
        addedAt: Date = .now,
        lastPlayedAt: Date? = nil,
        playCount: Int = 0,
        isFavourite: Bool = false
    ) {
        self.id = id
        self.trackKey = trackKey ?? "offline:\(id.uuidString)"
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.duration = duration
        self.fileName = fileName
        self.artworkFileName = artworkFileName
        self.sourceURLString = sourceURLString
        self.addedAt = addedAt
        self.lastPlayedAt = lastPlayedAt
        self.playCount = playCount
        self.isFavourite = isFavourite
    }

    var isAudioAvailable: Bool {
        !fileName.isEmpty
    }

    func toTrackItem() -> TrackItem {
        TrackItem(
            id: trackKey,
            title: title,
            artistName: artistName,
            albumTitle: albumTitle,
            duration: duration,
            artwork: nil,
            mediaPersistentID: nil,
            localAudioFileName: fileName.isEmpty ? nil : fileName,
            localArtworkFileName: artworkFileName,
            isPlayable: !fileName.isEmpty
        )
    }
}

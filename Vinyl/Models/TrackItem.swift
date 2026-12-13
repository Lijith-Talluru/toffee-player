import Foundation
import MusicKit

/// Domain representation of a playable song or track decoupled from raw MusicKit fetch types.
struct TrackItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let artistName: String
    let albumTitle: String?
    let duration: TimeInterval
    let artwork: Artwork?
    let mediaPersistentID: UInt64?
    let localAudioFileName: String?
    let localArtworkFileName: String?
    let song: Song?
    let track: Track?
    let isPlayable: Bool

    init(
        id: String,
        title: String,
        artistName: String,
        albumTitle: String? = nil,
        duration: TimeInterval = 0,
        artwork: Artwork? = nil,
        mediaPersistentID: UInt64? = nil,
        localAudioFileName: String? = nil,
        localArtworkFileName: String? = nil,
        song: Song? = nil,
        track: Track? = nil,
        isPlayable: Bool = true
    ) {
        self.id = id
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.duration = duration
        self.artwork = artwork
        self.mediaPersistentID = mediaPersistentID
        self.localAudioFileName = localAudioFileName
        self.localArtworkFileName = localArtworkFileName
        self.song = song
        self.track = track
        self.isPlayable = isPlayable
    }

    init(song: Song) {
        self.id = song.id.rawValue
        self.title = song.title
        self.artistName = song.artistName
        self.albumTitle = song.albumTitle
        self.duration = song.duration ?? 0
        self.artwork = song.artwork
        self.mediaPersistentID = nil
        self.localAudioFileName = nil
        self.localArtworkFileName = nil
        self.song = song
        self.track = .song(song)
        self.isPlayable = song.playParameters != nil
    }

    init(track: Track) {
        self.id = track.id.rawValue
        self.title = track.title
        self.artistName = track.artistName
        self.albumTitle = track.albumTitle
        self.duration = track.duration ?? 0
        self.artwork = track.artwork
        self.mediaPersistentID = nil
        self.localAudioFileName = nil
        self.localArtworkFileName = nil
        if case .song(let song) = track {
            self.song = song
        } else {
            self.song = nil
        }
        self.track = track
        self.isPlayable = track.playParameters != nil
    }

    static func == (lhs: TrackItem, rhs: TrackItem) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.artistName == rhs.artistName
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

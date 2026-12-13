import Foundation
import MusicKit

/// Unified playlist representation covering both Apple Music library playlists
/// and user-managed custom SwiftData playlists.
struct PlaylistItem: Identifiable, Hashable, Sendable {
    enum Source: String, Sendable {
        case appleMusicLibrary
        case localCustom
    }

    let id: String
    let name: String
    let descriptionText: String?
    let source: Source
    let isEditable: Bool
    let artwork: Artwork?
    let mediaPersistentID: UInt64?
    let localArtworkFileName: String?
    let playlist: Playlist?

    init(
        id: String,
        name: String,
        descriptionText: String? = nil,
        source: Source,
        isEditable: Bool,
        artwork: Artwork? = nil,
        mediaPersistentID: UInt64? = nil,
        localArtworkFileName: String? = nil,
        playlist: Playlist? = nil
    ) {
        self.id = id
        self.name = name
        self.descriptionText = descriptionText
        self.source = source
        self.isEditable = isEditable
        self.artwork = artwork
        self.mediaPersistentID = mediaPersistentID
        self.localArtworkFileName = localArtworkFileName
        self.playlist = playlist
    }

    init(playlist: Playlist) {
        self.id = playlist.id.rawValue
        self.name = playlist.name
        self.descriptionText = playlist.standardDescription
        self.source = .appleMusicLibrary
        self.isEditable = false
        self.artwork = playlist.artwork
        self.mediaPersistentID = nil
        self.localArtworkFileName = nil
        self.playlist = playlist
    }

    static func == (lhs: PlaylistItem, rhs: PlaylistItem) -> Bool {
        lhs.id == rhs.id && lhs.source == rhs.source && lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(source)
    }
}

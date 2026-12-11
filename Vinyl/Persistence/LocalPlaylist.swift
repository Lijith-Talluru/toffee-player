import Foundation
import SwiftData

/// Local user-managed custom playlist persisted via SwiftData.
/// Supports full CRUD (create, rename, delete, add/remove/reorder songs) independently
/// of Apple Music's ownership restrictions on curated or third-party playlists.
@Model
final class LocalPlaylist {
    @Attribute(.unique) var id: UUID
    var name: String
    var summary: String?
    @Attribute(.externalStorage) var customArtworkData: Data?
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \LocalPlaylistTrack.playlist)
    var tracks: [LocalPlaylistTrack]

    init(
        id: UUID = UUID(),
        name: String,
        summary: String? = nil,
        customArtworkData: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        tracks: [LocalPlaylistTrack] = []
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.customArtworkData = customArtworkData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.tracks = tracks
    }

    var sortedTracks: [LocalPlaylistTrack] {
        tracks.sorted { $0.sortOrder < $1.sortOrder }
    }
}

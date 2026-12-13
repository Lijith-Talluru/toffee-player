import Foundation
import MusicKit

/// Domain representation of an album in the user's library or catalog search.
struct AlbumItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let artistName: String
    let trackCount: Int
    let releaseDate: Date?
    let artwork: Artwork?
    let mediaPersistentID: UInt64?
    let localArtworkFileName: String?
    let album: Album?

    init(
        id: String,
        title: String,
        artistName: String,
        trackCount: Int = 0,
        releaseDate: Date? = nil,
        artwork: Artwork? = nil,
        mediaPersistentID: UInt64? = nil,
        localArtworkFileName: String? = nil,
        album: Album? = nil
    ) {
        self.id = id
        self.title = title
        self.artistName = artistName
        self.trackCount = trackCount
        self.releaseDate = releaseDate
        self.artwork = artwork
        self.mediaPersistentID = mediaPersistentID
        self.localArtworkFileName = localArtworkFileName
        self.album = album
    }

    init(album: Album) {
        self.id = album.id.rawValue
        self.title = album.title
        self.artistName = album.artistName
        self.trackCount = album.trackCount
        self.releaseDate = album.releaseDate
        self.artwork = album.artwork
        self.mediaPersistentID = nil
        self.localArtworkFileName = nil
        self.album = album
    }

    var releaseYearText: String? {
        guard let releaseDate else { return nil }
        return String(Calendar.current.component(.year, from: releaseDate))
    }

    static func == (lhs: AlbumItem, rhs: AlbumItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

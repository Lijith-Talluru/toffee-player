import Foundation
import MusicKit

/// Domain representation of an artist.
struct ArtistItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let artwork: Artwork?
    let artist: Artist?

    init(
        id: String,
        name: String,
        artwork: Artwork? = nil,
        artist: Artist? = nil
    ) {
        self.id = id
        self.name = name
        self.artwork = artwork
        self.artist = artist
    }

    init(artist: Artist) {
        self.id = artist.id.rawValue
        self.name = artist.name
        self.artwork = artist.artwork
        self.artist = artist
    }

    static func == (lhs: ArtistItem, rhs: ArtistItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

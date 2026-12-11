import SwiftData
import XCTest
@testable import Vinyl

@MainActor
final class LocalPlaylistTests: XCTestCase {
    func testPlaylistTracksPersistAndSortByOrder() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext

        let playlist = LocalPlaylist(name: "Late Night Vinyl")
        context.insert(playlist)

        let second = LocalPlaylistTrack(
            musicItemID: "id-2",
            title: "Second Track",
            artistName: "Artist B",
            sortOrder: 1,
            playlist: playlist
        )
        let first = LocalPlaylistTrack(
            musicItemID: "id-1",
            title: "First Track",
            artistName: "Artist A",
            sortOrder: 0,
            playlist: playlist
        )
        playlist.tracks.append(contentsOf: [second, first])
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<LocalPlaylist>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.sortedTracks.map(\.musicItemID), ["id-1", "id-2"])
    }
}

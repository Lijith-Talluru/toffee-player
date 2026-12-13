import SwiftData
import XCTest
@testable import Vinyl

@MainActor
final class OfflineLibraryTests: XCTestCase {
    func testParseTrackLinesSupportsNumberingBulletsAndArtistSeparator() {
        let input = """
        1. Nils Frahm - Says
        2) Miles Davis — Blue in Green
        - Aphex Twin – Avril 14th
        Midnight Groove
        """
        let parsed = OfflineMusicLibrary.parseTrackLines(from: input)
        XCTAssertEqual(parsed.count, 4)
        XCTAssertEqual(parsed[0].artist, "Nils Frahm")
        XCTAssertEqual(parsed[0].title, "Says")
        XCTAssertEqual(parsed[1].artist, "Miles Davis")
        XCTAssertEqual(parsed[1].title, "Blue in Green")
        XCTAssertEqual(parsed[2].artist, "Aphex Twin")
        XCTAssertEqual(parsed[2].title, "Avril 14th")
        XCTAssertEqual(parsed[3].artist, "Personal Collection")
        XCTAssertEqual(parsed[3].title, "Midnight Groove")
    }

    func testStarterPlaylistLinksAvailableOfflineTrackAndCreatesPlaceholders() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext

        let existing = OfflineTrack(
            title: "Says",
            artistName: "Nils Frahm",
            albumTitle: "Spaces",
            duration: 512,
            fileName: "nils-frahm-says.mp3",
            artworkFileName: "art-says.jpg"
        )
        context.insert(existing)
        try context.save()

        let summary = try OfflineMusicLibrary.shared.createStarterPlaylist(
            named: "Daily Focus",
            from: """
            Nils Frahm - Says
            Khruangbin - White Gloves
            """,
            in: context
        )

        XCTAssertEqual(summary.playlist.name, "Daily Focus")
        XCTAssertEqual(summary.totalEntries, 2)
        XCTAssertEqual(summary.linkedPlayableCount, 1)

        let playlistTracks = summary.playlist.sortedTracks.map { $0.toTrackItem() }
        XCTAssertEqual(playlistTracks.count, 2)
        XCTAssertEqual(playlistTracks[0].localAudioFileName, "nils-frahm-says.mp3")
        XCTAssertTrue(playlistTracks[0].isPlayable)
        XCTAssertNil(playlistTracks[1].localAudioFileName)
        XCTAssertFalse(playlistTracks[1].isPlayable)
    }

    func testEmptyPlaylistInputThrows() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        XCTAssertThrowsError(
            try OfflineMusicLibrary.shared.createStarterPlaylist(named: "Empty", from: "   \n ", in: container.mainContext)
        )
    }
}

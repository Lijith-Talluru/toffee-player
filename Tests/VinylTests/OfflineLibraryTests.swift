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
        Kalabhairava Astana by Agam Agarwal
        Midnight Groove
        """
        let parsed = OfflineMusicLibrary.parseTrackLines(from: input)
        XCTAssertEqual(parsed.count, 5)
        XCTAssertEqual(parsed[0].artist, "Nils Frahm")
        XCTAssertEqual(parsed[0].title, "Says")
        XCTAssertEqual(parsed[1].artist, "Miles Davis")
        XCTAssertEqual(parsed[1].title, "Blue in Green")
        XCTAssertEqual(parsed[2].artist, "Aphex Twin")
        XCTAssertEqual(parsed[2].title, "Avril 14th")
        XCTAssertEqual(parsed[3].artist, "Agam Agarwal")
        XCTAssertEqual(parsed[3].title, "Kalabhairava Astana")
        XCTAssertEqual(parsed[4].artist, "Personal Collection")
        XCTAssertEqual(parsed[4].title, "Midnight Groove")
    }

    func testSeedFavoritePlaylistsCreatesHindiAndGodsOnce() throws {
        let suiteName = "toffee.seed.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext

        OfflineMusicLibrary.shared.seedFavoritePlaylistsIfNeeded(in: context, defaults: defaults)
        OfflineMusicLibrary.shared.seedFavoritePlaylistsIfNeeded(in: context, defaults: defaults)

        let playlists = try context.fetch(FetchDescriptor<LocalPlaylist>())
        XCTAssertEqual(Set(playlists.map(\.name)), Set(["Hindi", "Gods"]))

        let hindi = try XCTUnwrap(playlists.first(where: { $0.name == "Hindi" }))
        let gods = try XCTUnwrap(playlists.first(where: { $0.name == "Gods" }))
        XCTAssertEqual(hindi.sortedTracks.count, 9)
        XCTAssertEqual(gods.sortedTracks.count, 3)
        XCTAssertEqual(gods.sortedTracks.first?.artistName, "Agam Agarwal")
    }

    func testCuratedMetadataMatchesDownloadedHindiFiles() {
        let filenames = [
            "Saiyaara Title Song  Ahaan Panday, Aneet Padda  Tanishk Bagchi, Faheem A, Arslan N  Irshad Kamil.m4a",
            "Wishes (PenduJatt.dev).mp3",
            "Bairan (PenduJatt.dev).mp3",
            "vidssave.com Barsaat - Banjaare (Official Video) 256KBPS.mp3",
            "vidssave.com Afusic - Pal Pal with @Talwiinder  (Official Visualiser) Prod. @AliSoomroMusic 48KBPS.mp3",
            "vidssave.com Bandhu 2.0 _ Shahid, Kriti, Rashmika_ Pritam _ Kavita _ Neeraj _ Irshad K _ Cocktail 2 _ 19th June 48KBPS.mp3",
            "vidssave.com Mashooqa (Full HD Video) Kriti Sanon, Shahid Kapoor, Rashmika Mandanna _ Cocktail 2 Songs _ Pritam 48KBPS.mp3",
            "vidssave.com Jab Talak (Full Video) Shahid, Kriti, Rashmika _ Pritam, Arijit Singh, Amitabh, Akasa _ Cocktail 2 48KBPS.mp3",
            "vidssave.com UDI UDI _  @Aneesh.Poojari x @sarkarmusic.25 x@HrudaySatam _ Official Music Video _ 2026 48KBPS.wav",
        ]

        let specs = filenames.compactMap { OfflineMusicLibrary.curatedMetadata(forBundledFileName: $0) }
        XCTAssertEqual(specs.count, 9)
        XCTAssertEqual(specs.map(\.sortOrder), Array(0...8))
        XCTAssertEqual(specs.map(\.title), [
            "Saiyaara",
            "Wishes",
            "Bairan",
            "Barsaat - Banjaare",
            "Pal Pal",
            "Bandhu 2.0",
            "Mashooqa",
            "Jab Talak",
            "Udi Udi",
        ])
    }

    func testDeduplicateOfflineTracksRemovesDuplicatesAndUpdatesPlaylists() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext

        let original = OfflineTrack(
            title: "Bairan",
            artistName: "Banjaare",
            albumTitle: "Bairan",
            duration: 150,
            fileName: "Bairan.mp3",
            playCount: 3
        )
        let dup1 = OfflineTrack(
            title: "Bairan",
            artistName: "Banjaare",
            albumTitle: "Bairan",
            duration: 150,
            fileName: "Bairan-2.mp3",
            playCount: 0
        )
        let dup2 = OfflineTrack(
            title: "Bairan",
            artistName: "Banjaare",
            albumTitle: "Bairan",
            duration: 150,
            fileName: "Bairan-3.mp3",
            playCount: 0
        )
        context.insert(original)
        context.insert(dup1)
        context.insert(dup2)

        let playlist = LocalPlaylist(name: "Hindi")
        context.insert(playlist)
        playlist.tracks.append(LocalPlaylistTrack(musicItemID: original.trackKey, title: "Bairan", artistName: "Banjaare", sortOrder: 0, playlist: playlist))
        playlist.tracks.append(LocalPlaylistTrack(musicItemID: dup1.trackKey, title: "Bairan", artistName: "Banjaare", sortOrder: 1, playlist: playlist))
        playlist.tracks.append(LocalPlaylistTrack(musicItemID: "legacy-biran", title: "Biran", artistName: "Personal Collection", sortOrder: 2, playlist: playlist))
        try context.save()

        OfflineMusicLibrary.shared.deduplicateOfflineTracks(in: context)

        let remaining = try context.fetch(FetchDescriptor<OfflineTrack>())
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.fileName, "Bairan.mp3")
        XCTAssertEqual(playlist.sortedTracks.count, 1)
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

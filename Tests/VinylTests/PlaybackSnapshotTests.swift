import XCTest
@testable import Vinyl

final class PlaybackSnapshotTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("VinylSnapshotTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory, FileManager.default.fileExists(atPath: tempDirectory.path) {
            try FileManager.default.removeItem(at: tempDirectory)
        }
    }

    func testSaveAndLoadSnapshotWithArtwork() throws {
        let store = SharedNowPlayingStore(baseDirectoryURL: tempDirectory)
        let snapshot = WidgetPlaybackSnapshot(
            trackID: "song-42",
            title: "So What",
            artist: "Miles Davis",
            albumTitle: "Kind of Blue",
            isPlaying: true,
            duration: 562,
            elapsedTime: 120,
            artworkFileName: "cover-42.jpg"
        )
        let fakeJPEG = Data([0xFF, 0xD8, 0xFF, 0xE0])

        try store.save(snapshot, artworkJPEGData: fakeJPEG)

        let loaded = store.loadSnapshot()
        XCTAssertEqual(loaded.trackID, "song-42")
        XCTAssertEqual(loaded.title, "So What")
        XCTAssertEqual(loaded.artist, "Miles Davis")
        XCTAssertTrue(loaded.isPlaying)

        let loadedArtwork = store.loadArtworkData(for: loaded)
        XCTAssertEqual(loadedArtwork, fakeJPEG)
        XCTAssertEqual(loaded.progressFraction, 120.0 / 562.0, accuracy: 0.001)
        XCTAssertNotNil(loaded.timerInterval)
    }

    func testClearRemovesSnapshotAndArtwork() throws {
        let store = SharedNowPlayingStore(baseDirectoryURL: tempDirectory)
        let snapshot = WidgetPlaybackSnapshot(
            trackID: "song-1",
            title: "Track",
            artist: "Artist",
            isPlaying: false,
            artworkFileName: "art.jpg"
        )
        try store.save(snapshot, artworkJPEGData: Data([0x01, 0x02]))
        try store.clear()

        let loaded = store.loadSnapshot()
        XCTAssertEqual(loaded, .idle)
        XCTAssertNil(store.loadArtworkData(for: snapshot))
    }
}

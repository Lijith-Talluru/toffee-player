import XCTest
@testable import Vinyl

final class LocalLoopbackBridgeTests: XCTestCase {
    func testLoopbackServerServesSnapshotAndArtworkToClient() async throws {
        let server = LocalLoopbackBridgeServer(port: 0)
        server.start()
        defer { server.stop() }

        // Wait briefly for NWListener to bind an ephemeral port
        var boundPort: UInt16 = 0
        for _ in 0..<25 {
            if server.activePort > 0 {
                boundPort = server.activePort
                break
            }
            try await Task.sleep(for: .milliseconds(40))
        }
        XCTAssertGreaterThan(boundPort, 0)

        let expectedSnapshot = WidgetPlaybackSnapshot(
            trackID: "offline:test-1",
            title: "Saiyaara",
            artist: "Tanishk Bagchi",
            albumTitle: "Hindi Collection",
            isPlaying: true,
            duration: 214,
            elapsedTime: 48,
            artworkFileName: "art-test.jpg",
            isShuffleEnabled: true,
            repeatModeRaw: "all"
        )
        let fakeJPEG = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])

        server.update(snapshot: expectedSnapshot, artworkData: fakeJPEG)

        let fetchedSnapshot = await LocalLoopbackBridgeClient.fetchSnapshot(port: boundPort)
        XCTAssertEqual(fetchedSnapshot?.trackID, "offline:test-1")
        XCTAssertEqual(fetchedSnapshot?.title, "Saiyaara")
        XCTAssertEqual(fetchedSnapshot?.artist, "Tanishk Bagchi")
        XCTAssertEqual(fetchedSnapshot?.isPlaying, true)
        XCTAssertEqual(fetchedSnapshot?.isShuffleEnabled, true)
        XCTAssertEqual(fetchedSnapshot?.repeatModeRaw, "all")

        let fetchedArtwork = await LocalLoopbackBridgeClient.fetchArtwork(port: boundPort)
        XCTAssertEqual(fetchedArtwork, fakeJPEG)
    }
}

import XCTest
@testable import Vinyl

@MainActor
final class LiveActivityAndIntentsTests: XCTestCase {
    func testContentStateTimerIntervalValidOnlyWhenPlaying() {
        let now = Date(timeIntervalSince1970: 5_000)
        let playingState = ToffeePlaybackAttributes.ContentState(
            trackID: "t1",
            title: "Says",
            artist: "Nils Frahm",
            isPlaying: true,
            elapsedAtUpdate: 30,
            duration: 300,
            playbackStartDate: now.addingTimeInterval(-30)
        )
        XCTAssertNotNil(playingState.timerInterval)
        XCTAssertEqual(playingState.timerInterval?.upperBound.timeIntervalSince(playingState.timerInterval!.lowerBound) ?? 0, 300, accuracy: 0.001)

        let pausedState = ToffeePlaybackAttributes.ContentState(
            trackID: "t1",
            title: "Says",
            artist: "Nils Frahm",
            isPlaying: false,
            elapsedAtUpdate: 30,
            duration: 300,
            playbackStartDate: nil
        )
        XCTAssertNil(pausedState.timerInterval)
    }

    func testPlaybackIntentBridgeThrowsWhenUnregistered() {
        let original = PlaybackIntentBridge.shared.handler
        PlaybackIntentBridge.shared.handler = nil
        defer { PlaybackIntentBridge.shared.handler = original }

        XCTAssertThrowsError(try PlaybackIntentBridge.shared.requireHandler()) { error in
            XCTAssertTrue(error is PlaybackIntentError)
        }
    }
}

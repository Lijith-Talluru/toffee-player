import XCTest
@testable import Vinyl

final class ToffeeMascotStateMapperTests: XCTestCase {
    func testPlayingMapsToListeningByDefault() {
        let playing = PlaybackStateSnapshot(
            currentTrack: TrackItem(id: "1", title: "Says", artistName: "Nils Frahm"),
            status: .playing,
            elapsedTime: 10,
            duration: 100,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )

        let inputs = ToffeeMascotStateMapper.map(snapshot: playing, preferredMode: .automatic)
        XCTAssertTrue(inputs.isPlaying)
        XCTAssertFalse(inputs.isPaused)
        XCTAssertFalse(inputs.isSinging)
        XCTAssertFalse(inputs.isDancing)
        XCTAssertFalse(inputs.isSleeping)
    }

    func testSingingAndDancingModesReflectInInputs() {
        let playing = PlaybackStateSnapshot(
            currentTrack: TrackItem(id: "1", title: "Says", artistName: "Nils Frahm"),
            status: .playing,
            elapsedTime: 10,
            duration: 100,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )

        let singing = ToffeeMascotStateMapper.map(snapshot: playing, preferredMode: .singing)
        XCTAssertTrue(singing.isPlaying)
        XCTAssertTrue(singing.isSinging)
        XCTAssertEqual(singing.mood, 1)

        let dancing = ToffeeMascotStateMapper.map(snapshot: playing, preferredMode: .dancing)
        XCTAssertTrue(dancing.isPlaying)
        XCTAssertTrue(dancing.isDancing)
        XCTAssertGreaterThanOrEqual(dancing.energy, 0.8)
    }

    func testPausedAndEmptyStates() {
        let paused = PlaybackStateSnapshot(
            currentTrack: TrackItem(id: "1", title: "Says", artistName: "Nils Frahm"),
            status: .paused,
            elapsedTime: 10,
            duration: 100,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )
        let pausedInputs = ToffeeMascotStateMapper.map(snapshot: paused)
        XCTAssertFalse(pausedInputs.isPlaying)
        XCTAssertTrue(pausedInputs.isPaused)

        let emptyInputs = ToffeeMascotStateMapper.map(snapshot: .empty, context: .emptyState)
        XCTAssertFalse(emptyInputs.isPlaying)
        XCTAssertTrue(emptyInputs.isSleeping)
        XCTAssertEqual(emptyInputs.mood, 2)
    }
}

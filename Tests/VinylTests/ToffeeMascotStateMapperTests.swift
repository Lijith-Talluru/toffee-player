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

    func testPuppetStateAndPoseReflectExpressionsAndProps() {
        let playing = PlaybackStateSnapshot(
            currentTrack: TrackItem(id: "1", title: "Says", artistName: "Nils Frahm"),
            status: .playing,
            elapsedTime: 10,
            duration: 100,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )
        let listening = ToffeeMascotStateMapper.map(snapshot: playing, preferredMode: .listening)
        let listeningState = ToffeePuppetState.resolve(from: listening)
        XCTAssertEqual(listeningState, .listening)
        let listeningPose = ToffeePuppetPose.evaluate(state: listeningState, elapsed: 0.5, energy: listening.energy)
        XCTAssertTrue(listeningPose.showHeadphones)
        XCTAssertFalse(listeningPose.showMicrophone)
        XCTAssertEqual(listeningPose.expression, .open)

        let singing = ToffeeMascotStateMapper.map(snapshot: playing, preferredMode: .singing)
        let singingState = ToffeePuppetState.resolve(from: singing)
        XCTAssertEqual(singingState, .singing)
        let singingPose = ToffeePuppetPose.evaluate(state: singingState, elapsed: 0.5, energy: singing.energy)
        XCTAssertTrue(singingPose.showMicrophone)
        XCTAssertFalse(singingPose.showHeadphones)
        XCTAssertEqual(singingPose.expression, .happy)

        let sleeping = ToffeeMascotStateMapper.map(snapshot: .empty, context: .emptyState)
        let sleepingState = ToffeePuppetState.resolve(from: sleeping)
        XCTAssertEqual(sleepingState, .sleeping)
        let sleepingPose = ToffeePuppetPose.evaluate(state: sleepingState, elapsed: 0.5, energy: sleeping.energy)
        XCTAssertEqual(sleepingPose.expression, .sleepy)
        XCTAssertNotNil(sleepingPose.sleepZPhase)
    }
}

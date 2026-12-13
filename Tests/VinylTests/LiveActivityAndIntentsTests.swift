import AppIntents
import XCTest
@testable import Vinyl

@MainActor
private final class SpyPlaybackIntentHandler: PlaybackIntentHandling {
    var requestedStates: [Bool] = []
    var nextCalls = 0
    var previousCalls = 0
    var shuffleCalls = 0
    var repeatCalls = 0
    var playlistCalls: [(String, Bool)] = []

    func setPlaybackStateFromIntent(isPlaying: Bool) async throws {
        requestedStates.append(isPlaying)
    }

    func togglePlayPauseFromIntent() async throws {
        let current = requestedStates.last ?? false
        requestedStates.append(!current)
    }

    func skipToNextFromIntent() async throws {
        nextCalls += 1
    }

    func skipToPreviousFromIntent() async throws {
        previousCalls += 1
    }

    func toggleShuffleFromIntent() async throws {
        shuffleCalls += 1
    }

    func cycleRepeatModeFromIntent() async throws {
        repeatCalls += 1
    }

    func playPlaylistFromIntent(id: String, isLocalCustom: Bool) async throws {
        playlistCalls.append((id, isLocalCustom))
    }
}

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

    private func executeAsSetValueIntent<I: SetValueIntent>(_ intent: I) async throws where I.ValueType == Bool {
        _ = try await intent.perform()
    }

    func testTogglePlayPauseIntentConformsToSetValueIntentAndSetsRequestedState() async throws {
        let spy = SpyPlaybackIntentHandler()
        let original = PlaybackIntentBridge.shared.handler
        PlaybackIntentBridge.shared.handler = spy
        defer { PlaybackIntentBridge.shared.handler = original }

        try await executeAsSetValueIntent(TogglePlayPauseIntent(value: true))
        try await executeAsSetValueIntent(TogglePlayPauseIntent(value: true))
        try await executeAsSetValueIntent(TogglePlayPauseIntent(value: false))

        // Verifies explicit state setting (true, true, false) rather than blind toggling
        XCTAssertEqual(spy.requestedStates, [true, true, false])
    }

    func testNextAndPreviousTrackIntentsInvokeHandler() async throws {
        let spy = SpyPlaybackIntentHandler()
        let original = PlaybackIntentBridge.shared.handler
        PlaybackIntentBridge.shared.handler = spy
        defer { PlaybackIntentBridge.shared.handler = original }

        _ = try await NextTrackIntent().perform()
        _ = try await PreviousTrackIntent().perform()

        XCTAssertEqual(spy.nextCalls, 1)
        XCTAssertEqual(spy.previousCalls, 1)
    }

    func testWidgetSyncCoordinatorImmediatelyPersistsPlaybackStateToStore() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VinylSyncCoordinatorTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SharedNowPlayingStore(baseDirectoryURL: tempDir)
        let coordinator = WidgetSyncCoordinator(store: store)

        let playing = PlaybackStateSnapshot(
            currentTrack: TrackItem(id: "t1", title: "Says", artistName: "Nils Frahm", albumTitle: "Spaces", duration: 500),
            status: .playing,
            elapsedTime: 12,
            duration: 500,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )
        coordinator.sync(snapshot: playing)
        XCTAssertTrue(store.loadSnapshot().isPlaying)
        XCTAssertEqual(store.loadSnapshot().title, "Says")

        let paused = PlaybackStateSnapshot(
            currentTrack: playing.currentTrack,
            status: .paused,
            elapsedTime: 15,
            duration: 500,
            isShuffleEnabled: false,
            repeatMode: .off,
            queueCount: 1
        )
        coordinator.sync(snapshot: paused)
        XCTAssertFalse(store.loadSnapshot().isPlaying)
    }
}

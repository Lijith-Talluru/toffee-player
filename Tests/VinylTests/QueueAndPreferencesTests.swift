import XCTest
@testable import Vinyl

@MainActor
final class QueueAndPreferencesTests: XCTestCase {
    func testQueueOperationsMoveRemoveAndClearUpNext() async throws {
        let playback = PreviewPlaybackService()
        let viewModel = NowPlayingViewModel(playbackService: playback)

        XCTAssertEqual(viewModel.snapshot.queueCount, PreviewFixtures.tracks.count)
        XCTAssertEqual(viewModel.snapshot.currentQueueIndex, 0)

        // Move index 2 ("Avril 14th") to index 1
        try await playback.moveQueueItem(from: IndexSet(integer: 2), to: 1)
        XCTAssertEqual(viewModel.snapshot.queueItems[1].title, "Avril 14th")
        XCTAssertEqual(viewModel.snapshot.currentQueueIndex, 0)

        // Remove index 1
        try await playback.removeQueueItems(at: IndexSet(integer: 1))
        XCTAssertEqual(viewModel.snapshot.queueCount, PreviewFixtures.tracks.count - 1)

        // Clear up next leaves only active track
        try await playback.clearUpNext()
        XCTAssertEqual(viewModel.snapshot.queueCount, 1)
        XCTAssertEqual(viewModel.snapshot.currentTrack?.id, PreviewFixtures.tracks[0].id)
    }

    func testUserPreferencesSearchHistoryAndAppearance() throws {
        let suiteName = "toffee.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = UserPreferences(defaults: defaults)
        XCTAssertEqual(prefs.appearanceMode, .light)

        prefs.appearanceMode = .dark
        prefs.recordSearchQuery("Miles Davis")
        prefs.recordSearchQuery("Nils Frahm")
        prefs.recordSearchQuery("miles davis") // Deduplicates case-insensitively and moves to top

        XCTAssertEqual(prefs.searchHistory, ["miles davis", "Nils Frahm"])

        prefs.removeSearchQuery("Nils Frahm")
        XCTAssertEqual(prefs.searchHistory, ["miles davis"])

        prefs.clearSearchHistory()
        XCTAssertTrue(prefs.searchHistory.isEmpty)
    }
}

import XCTest
@testable import Vinyl

@MainActor
final class ViewModelStateTests: XCTestCase {
    func testLibraryFilteringNarrowsSongsAndAlbums() async {
        let musicService = PreviewMusicService()
        let playbackService = PreviewPlaybackService()
        let authService = PreviewAuthorizationService()

        let viewModel = LibraryViewModel(
            musicService: musicService,
            playbackService: playbackService,
            authService: authService
        )

        await viewModel.loadLibrary()
        XCTAssertEqual(viewModel.songs.count, PreviewFixtures.tracks.count)

        viewModel.filterText = "Miles"
        XCTAssertEqual(viewModel.filteredSongs.map(\.artistName), ["Miles Davis"])
        XCTAssertEqual(viewModel.filteredAlbums.map(\.title), ["Kind of Blue"])
    }

    func testNowPlayingViewModelControlsUpdatePlaybackState() async {
        let playbackService = PreviewPlaybackService()
        let viewModel = NowPlayingViewModel(playbackService: playbackService)

        XCTAssertTrue(viewModel.snapshot.isPlaying)
        viewModel.togglePlayPause()
        await Task.yield()
        XCTAssertFalse(viewModel.snapshot.isPlaying)

        viewModel.toggleShuffle()
        XCTAssertTrue(viewModel.snapshot.isShuffleEnabled)

        viewModel.cycleRepeatMode()
        XCTAssertEqual(viewModel.snapshot.repeatMode, .all)
        viewModel.cycleRepeatMode()
        XCTAssertEqual(viewModel.snapshot.repeatMode, .one)
        viewModel.cycleRepeatMode()
        XCTAssertEqual(viewModel.snapshot.repeatMode, .off)
    }
}

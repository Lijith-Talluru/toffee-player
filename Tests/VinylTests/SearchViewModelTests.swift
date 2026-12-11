import XCTest
@testable import Vinyl

@MainActor
final class SearchViewModelTests: XCTestCase {
    func testSearchReturnsExpectedHitsAndClearsOnEmptyQuery() async {
        let viewModel = SearchViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        )

        await viewModel.performSearch(for: "Miles")
        XCTAssertEqual(viewModel.results.songs.map(\.artistName), ["Miles Davis"])
        XCTAssertEqual(viewModel.results.albums.map(\.title), ["Kind of Blue"])
        XCTAssertEqual(viewModel.results.artists.map(\.name), ["Miles Davis"])

        viewModel.updateQuery("   ")
        XCTAssertTrue(viewModel.results.isEmpty)
    }
}

import XCTest
@testable import Vinyl

@MainActor
final class AppRouterTests: XCTestCase {
    func testHandleNowPlayingDeepLink() {
        let router = AppRouter()
        router.handleIncomingURL(AppGroupConfig.nowPlayingDeepLinkURL)
        XCTAssertTrue(router.isNowPlayingPresented)
    }

    func testHandlePlaylistDeepLinkRoutesToLibrary() throws {
        let router = AppRouter()
        let url = try XCTUnwrap(URL(string: "vinyl://playlists/custom-123"))
        router.handleIncomingURL(url)
        XCTAssertEqual(router.selectedTab, .library)
        XCTAssertEqual(router.pendingPlaylistID, "custom-123")
    }

    func testHandleSettingsDeepLink() throws {
        let router = AppRouter()
        let url = try XCTUnwrap(URL(string: "vinyl://settings"))
        router.handleIncomingURL(url)
        XCTAssertEqual(router.selectedTab, .settings)
    }
}

import SwiftData
import XCTest
@testable import Vinyl

@MainActor
final class PlaylistOperationsTests: XCTestCase {
    func testCreateRenameAddReorderRemoveDelete() throws {
        let container = try PersistenceController.makeContainer(inMemory: true)
        let context = container.mainContext

        let viewModel = PlaylistsViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        )

        // Create
        viewModel.createPlaylist(name: "Evening Spin", summary: "Jazz", in: context)
        var playlists = try context.fetch(FetchDescriptor<LocalPlaylist>())
        XCTAssertEqual(playlists.count, 1)
        let playlist = try XCTUnwrap(playlists.first)
        XCTAssertEqual(playlist.name, "Evening Spin")

        // Rename
        viewModel.renamePlaylist(playlist, to: "Midnight Jazz", summary: nil, in: context)
        XCTAssertEqual(playlist.name, "Midnight Jazz")

        // Add tracks
        viewModel.addTrack(PreviewFixtures.tracks[0], to: playlist, in: context)
        viewModel.addTrack(PreviewFixtures.tracks[1], to: playlist, in: context)
        viewModel.addTrack(PreviewFixtures.tracks[2], to: playlist, in: context)
        XCTAssertEqual(playlist.sortedTracks.map(\.title), ["Says", "Blue in Green", "Avril 14th"])

        // Reorder (move index 2 to 0)
        viewModel.moveTracks(from: IndexSet(integer: 2), to: 0, in: playlist, context: context)
        XCTAssertEqual(playlist.sortedTracks.map(\.title), ["Avril 14th", "Says", "Blue in Green"])

        // Remove middle track
        viewModel.removeTracks(at: IndexSet(integer: 1), from: playlist, in: context)
        XCTAssertEqual(playlist.sortedTracks.map(\.title), ["Avril 14th", "Blue in Green"])
        XCTAssertEqual(playlist.sortedTracks.map(\.sortOrder), [0, 1])

        // Delete playlist
        viewModel.deletePlaylist(playlist, in: context)
        playlists = try context.fetch(FetchDescriptor<LocalPlaylist>())
        XCTAssertTrue(playlists.isEmpty)
    }
}

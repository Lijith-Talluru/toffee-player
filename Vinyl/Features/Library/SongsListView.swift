import SwiftUI

struct SongsListView: View {
    let tracks: [TrackItem]
    let currentTrackID: String?
    let isPlaying: Bool
    let onSelectTrack: (TrackItem) -> Void
    let onAddToPlaylist: (TrackItem) -> Void
    var onPlayNext: ((TrackItem) -> Void)? = nil
    var onAddToQueue: ((TrackItem) -> Void)? = nil

    var body: some View {
        List(tracks) { track in
            TrackRowView(
                track: track,
                isCurrentTrack: track.id == currentTrackID,
                isPlaying: isPlaying,
                onTap: { onSelectTrack(track) },
                onAddToPlaylist: { onAddToPlaylist(track) },
                onPlayNext: onPlayNext.map { handler in { handler(track) } },
                onAddToQueue: onAddToQueue.map { handler in { handler(track) } }
            )
            .listRowBackground(ToffeeTheme.Colors.background)
            .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
    }
}

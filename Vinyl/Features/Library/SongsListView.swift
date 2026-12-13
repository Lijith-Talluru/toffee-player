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
        Group {
            if tracks.isEmpty {
                VStack(spacing: ToffeeTheme.Spacing.md) {
                    ToffeeMascotView(style: .hero(size: 96, includeWordmark: false))
                    Text("No Offline Songs Yet")
                        .font(ToffeeTypography.sectionTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    Text("Tap + at the top right to import MP3/M4A files, download direct audio links, or create a playlist from your favorite tracklist.")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, ToffeeTheme.Spacing.xl)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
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
    }
}

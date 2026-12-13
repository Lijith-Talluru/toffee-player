import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetLargeView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(entry.snapshot.isPlaying ? "NOW SINGING" : "TOFFEE PLAYER")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                Spacer()
                if let album = entry.snapshot.albumTitle, !album.isEmpty {
                    Text(album)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .lineLimit(1)
                }
            }

            // Singing Toffee hero (or album sleeve with Singing Toffee companion badge)
            WidgetAlbumSleeveView(
                artworkData: entry.artworkData,
                size: 158,
                cornerRadius: 16,
                showCompanionBadge: true,
                preferSingingMascot: true,
                frameIndex: entry.mascotFrameIndex
            )

            VStack(spacing: 3) {
                Text(entry.snapshot.isEmpty ? "Quiet Paper Music" : entry.snapshot.title)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.isEmpty ? "Tap Play to listen with Toffee" : entry.snapshot.artist)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }

            WidgetMusicStatusBar(snapshot: entry.snapshot, showTimestamps: true, compact: false)

            WidgetPlaybackControlsRow(
                isPlaying: entry.snapshot.isPlaying,
                buttonSize: 38,
                playButtonSize: 46,
                spacing: 22
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

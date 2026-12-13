import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetMediumView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    var body: some View {
        HStack(spacing: 14) {
            WidgetAlbumSleeveView(
                artworkData: entry.artworkData,
                size: 110,
                cornerRadius: 14,
                showCompanionBadge: true,
                preferSingingMascot: true,
                frameIndex: entry.mascotFrameIndex
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.snapshot.isPlaying ? "NOW SINGING" : "TOFFEE PLAYER")
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(WidgetPalette.accent(colorScheme))
                    Spacer()
                    Image(systemName: entry.snapshot.isPlaying ? "waveform" : "music.note")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(WidgetPalette.accent(colorScheme))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.isEmpty ? "Quiet Paper Music" : entry.snapshot.title)
                        .font(.system(size: 15.5, weight: .semibold, design: .serif))
                        .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                        .lineLimit(1)

                    Text(entry.snapshot.isEmpty ? "Tap Play or open your mixes" : entry.snapshot.artist)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .lineLimit(1)
                }

                WidgetMusicStatusBar(snapshot: entry.snapshot, showTimestamps: true, compact: true)

                Spacer(minLength: 2)

                WidgetPlaybackControlsRow(
                    isPlaying: entry.snapshot.isPlaying,
                    buttonSize: 30,
                    playButtonSize: 34,
                    spacing: 10
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

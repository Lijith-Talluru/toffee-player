import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetSmallView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                WidgetAlbumSleeveView(
                    artworkData: entry.artworkData,
                    size: 56,
                    cornerRadius: 12,
                    showCompanionBadge: true,
                    preferSingingMascot: true,
                    frameIndex: entry.mascotFrameIndex
                )

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    if AppGroupConfig.isAppGroupEnabled {
                        Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                            playPauseCircle
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button(intent: ToggleWidgetPlaybackIntent()) {
                            playPauseCircle
                        }
                        .buttonStyle(.plain)
                    }

                    Button(intent: NextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                            .frame(width: 28, height: 28)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(entry.snapshot.isPlaying ? "SINGING" : "TOFFEE PLAYER")
                    .font(.system(size: 8.5, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))

                Text(entry.snapshot.isEmpty ? "Toffee Singing" : entry.snapshot.title)
                    .font(.system(size: 13.5, weight: .semibold, design: .serif))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.isEmpty ? "Tap Play or open mix" : entry.snapshot.artist)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }

            Spacer(minLength: 2)

            WidgetMusicStatusBar(snapshot: entry.snapshot, showTimestamps: true, compact: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var playPauseCircle: some View {
        Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
            .frame(width: 32, height: 32)
            .background(WidgetPalette.accent(colorScheme), in: Circle())
    }
}

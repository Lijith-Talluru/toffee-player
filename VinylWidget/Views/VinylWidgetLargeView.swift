import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetLargeView: View {
    let entry: VinylTimelineEntry

    private var theme: ToffeeWidgetTheme { entry.theme }

    private var displayTitle: String {
        entry.snapshot.isEmpty ? "Toffee Player" : entry.snapshot.title
    }

    private var displayArtist: String {
        entry.snapshot.isEmpty ? "Tap Play to spin your offline tracks" : entry.snapshot.artist
    }

    var body: some View {
        ZStack {
            if theme == .dreamingDark {
                WidgetSakuraBackdrop()
            }

            VStack(spacing: 12) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "music.note")
                            .font(.system(size: 11, weight: .semibold))
                        Text(entry.snapshot.isPlaying ? "NOW PLAYING" : "TOFFEE PLAYER")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.3)
                    }
                    .foregroundStyle(WidgetPalette.secondaryText(theme))

                    Spacer()

                    Image(systemName: "waveform")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WidgetPalette.primaryText(theme).opacity(0.85))
                }

                WidgetToffeePoseView(
                    theme: theme,
                    frameIndex: entry.mascotFrameIndex,
                    compact: false
                )
                .frame(width: 162, height: 152)

                VStack(spacing: 3) {
                    Text(displayTitle)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(WidgetPalette.primaryText(theme))
                        .lineLimit(1)

                    Text(displayArtist)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(WidgetPalette.secondaryText(theme))
                        .lineLimit(1)
                }

                WidgetMusicStatusBar(snapshot: entry.snapshot, theme: theme)

                WidgetPlaybackControlsRow(
                    isPlaying: entry.snapshot.isPlaying,
                    theme: theme,
                    isShuffleEnabled: entry.snapshot.isShuffleEnabled,
                    repeatModeRaw: entry.snapshot.repeatModeRaw,
                    includeShuffleRepeat: true,
                    playCircleSize: 44,
                    iconSize: 16,
                    spacing: 18
                )
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

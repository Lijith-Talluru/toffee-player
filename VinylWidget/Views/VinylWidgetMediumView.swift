import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetMediumView: View {
    let entry: VinylTimelineEntry

    private var theme: ToffeeWidgetTheme { entry.theme }

    private var displayTitle: String {
        entry.snapshot.isEmpty ? "Toffee Player" : entry.snapshot.title
    }

    private var displayArtist: String {
        entry.snapshot.isEmpty ? "Tap Play to spin" : entry.snapshot.artist
    }

    var body: some View {
        switch theme {
        case .cozyPaper:
            cozyPaperLayout
        case .dreamingDark:
            dreamingDarkLayout
        case .singingDark, .sleepyDark:
            leftMascotDarkLayout
        }
    }

    // 1:1 to "Cigarettes / Arctic Monkeys" and "Good Days / SZA"
    private var leftMascotDarkLayout: some View {
        ZStack(alignment: .bottomLeading) {
            Image(systemName: "pawprint.fill")
                .font(.system(size: 15))
                .foregroundStyle(Color.white.opacity(0.08))
                .padding(.leading, 12)
                .padding(.bottom, 10)

            HStack(alignment: .bottom, spacing: 8) {
                WidgetToffeePoseView(
                    theme: theme,
                    frameIndex: entry.mascotFrameIndex,
                    compact: true
                )
                .frame(width: 132, height: 138)
                .padding(.leading, 4)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Spacer()
                        Image(systemName: "waveform")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(theme).opacity(0.85))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayTitle)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(theme))
                            .lineLimit(1)

                        Text(displayArtist)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(WidgetPalette.secondaryText(theme))
                            .lineLimit(1)
                    }

                    WidgetMusicStatusBar(snapshot: entry.snapshot, theme: theme)

                    WidgetPlaybackControlsRow(
                        isPlaying: entry.snapshot.isPlaying,
                        theme: theme,
                        includeShuffleRepeat: false,
                        playCircleSize: 38,
                        iconSize: 15,
                        spacing: 16
                    )
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 14)
                .padding(.trailing, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // 1:1 to "Snooze / SZA" Warm Cream Paper Layout
    private var cozyPaperLayout: some View {
        VStack(spacing: 4) {
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "music.note")
                        .font(.system(size: 11, weight: .semibold))
                    Text(entry.snapshot.isPlaying ? "Now Playing" : "Toffee Player")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(WidgetPalette.secondaryText(theme))

                Spacer()

                Image(systemName: "waveform")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(theme))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(displayTitle)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(WidgetPalette.primaryText(theme))
                            .lineLimit(1)

                        Text(displayArtist)
                            .font(.system(size: 12.5, weight: .regular))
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
                        playCircleSize: 36,
                        iconSize: 13.5,
                        spacing: 10
                    )
                }
                .padding(.leading, 16)
                .padding(.bottom, 12)

                WidgetToffeePoseView(
                    theme: theme,
                    frameIndex: entry.mascotFrameIndex,
                    compact: true
                )
                .frame(width: 130, height: 118)
                .padding(.trailing, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // 1:1 to "Dreaming / Mac Miller" Sakura Dark Layout
    private var dreamingDarkLayout: some View {
        ZStack {
            WidgetSakuraBackdrop()

            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(theme).opacity(0.85))
                        Text("TOFFEE PLAYER")
                            .font(.system(size: 9, weight: .semibold))
                            .tracking(1.3)
                            .foregroundStyle(WidgetPalette.secondaryText(theme))
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(displayTitle)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(theme))
                            .lineLimit(1)

                        Text(displayArtist)
                            .font(.system(size: 12, weight: .regular))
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
                        playCircleSize: 36,
                        iconSize: 13.5,
                        spacing: 10
                    )
                }
                .padding(.leading, 16)
                .padding(.vertical, 12)

                ZStack(alignment: .topLeading) {
                    WidgetToffeePoseView(
                        theme: theme,
                        frameIndex: entry.mascotFrameIndex,
                        compact: true
                    )
                    .frame(width: 128, height: 128)

                    Image(systemName: "music.note")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WidgetPalette.primaryText(theme).opacity(0.85))
                        .padding(.leading, 8)
                        .padding(.top, 10)
                }
                .padding(.trailing, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

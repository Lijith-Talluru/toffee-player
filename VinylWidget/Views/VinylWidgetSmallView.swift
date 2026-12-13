import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetSmallView: View {
    let entry: VinylTimelineEntry

    private var theme: ToffeeWidgetTheme { entry.theme }

    var body: some View {
        if theme == .cozyPaper {
            // 1:1 to Bottom-Left Cream Resting Widget
            VStack(spacing: 6) {
                HStack {
                    Spacer()
                    Image(systemName: "music.note")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(WidgetPalette.primaryText(theme))
                }
                .padding(.top, 10)
                .padding(.trailing, 14)

                Spacer(minLength: 0)

                ZStack(alignment: .topLeading) {
                    Image("ToffeeSleeping")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(maxWidth: 118, maxHeight: 82)
                        .offset(y: entry.mascotFrameIndex.isMultiple(of: 2) ? 0 : 1.5)

                    Image(systemName: "heart.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(Color(red: 0.78, green: 0.54, blue: 0.50).opacity(0.65))
                        .offset(x: 6, y: -2)
                }

                if AppGroupConfig.isAppGroupEnabled {
                    Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                        waveformBadge
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: ToggleWidgetPlaybackIntent()) {
                        waveformBadge
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // 1:1 to Top-Left Dark Full-Bleed Singing Toffee + Corner Pause Circle
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Image(systemName: "music.note")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WidgetPalette.secondaryText(theme))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(14)

                    Image(systemName: "music.note")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WidgetPalette.accent(theme).opacity(0.85))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(14)

                    WidgetToffeePoseView(
                        theme: theme,
                        frameIndex: entry.mascotFrameIndex,
                        compact: true
                    )
                    .padding(.top, 8)
                    .padding(.horizontal, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if AppGroupConfig.isAppGroupEnabled {
                    Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                        cornerPlayPauseButton
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                } else {
                    Button(intent: ToggleWidgetPlaybackIntent()) {
                        cornerPlayPauseButton
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var waveformBadge: some View {
        Image(systemName: "waveform")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(WidgetPalette.primaryText(theme))
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
    }

    private var cornerPlayPauseButton: some View {
        Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(WidgetPalette.primaryText(theme))
            .offset(x: entry.snapshot.isPlaying ? 0 : 1)
            .frame(width: 36, height: 36)
            .background(Color.black.opacity(0.55), in: Circle())
            .overlay {
                Circle()
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
    }
}

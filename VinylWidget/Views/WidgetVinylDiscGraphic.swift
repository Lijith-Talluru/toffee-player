import AppIntents
import SwiftUI
import UIKit

/// Palette adapter matching Toffee Player's 1:1 dark matte charcoal (`#141414`)
/// and warm cream paper (`#F4EFE6`) Home Screen widget styles.
enum WidgetPalette {
    static func background(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.957, green: 0.937, blue: 0.902) // #F4EFE6 Warm Cream Paper
            : Color(red: 0.078, green: 0.078, blue: 0.078) // #141414 Matte Charcoal
    }

    static func primaryText(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.090, green: 0.082, blue: 0.075) // #171513 Sumi Ink
            : Color(red: 0.969, green: 0.957, blue: 0.937) // #F7F4EF Warm White
    }

    static func secondaryText(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.435, green: 0.396, blue: 0.361) // #6F655C Soft Sepia
            : Color(red: 0.627, green: 0.608, blue: 0.584) // #A09B95 Soft Grey
    }

    static func accent(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.149, green: 0.129, blue: 0.118) // #26211E Deep Espresso Ink
            : Color(red: 0.910, green: 0.847, blue: 0.761) // #E8D8C2 Toffee Cream
    }

    static func trackBackground(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.843, green: 0.808, blue: 0.757)
            : Color.white.opacity(0.18)
    }

    static func playCircleFill(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.125, green: 0.114, blue: 0.106)
            : Color(red: 0.922, green: 0.867, blue: 0.788)
    }

    static func playCircleIcon(_ theme: ToffeeWidgetTheme) -> Color {
        theme.isLightPaper
            ? Color(red: 0.973, green: 0.961, blue: 0.941)
            : Color(red: 0.090, green: 0.082, blue: 0.075)
    }

    static func controlBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)
    }
}

/// Thin sleek horizontal playback progress bar with circular thumb indicator
/// and monospaced elapsed / duration timestamps underneath.
struct WidgetMusicStatusBar: View {
    let snapshot: WidgetPlaybackSnapshot
    let theme: ToffeeWidgetTheme

    var body: some View {
        VStack(spacing: 5) {
            if let interval = snapshot.timerInterval {
                ProgressView(timerInterval: interval, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(WidgetPalette.accent(theme))
            } else {
                GeometryReader { proxy in
                    let width = max(1, proxy.size.width)
                    let fraction = snapshot.duration > 0 ? snapshot.progressFraction : 0.0
                    let fillWidth = max(4, width * fraction)

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(WidgetPalette.trackBackground(theme))
                            .frame(height: 3)

                        Capsule()
                            .fill(WidgetPalette.accent(theme))
                            .frame(width: fillWidth, height: 3)

                        Circle()
                            .fill(WidgetPalette.accent(theme))
                            .frame(width: 7, height: 7)
                            .offset(x: min(max(0, fillWidth - 3.5), max(0, width - 7)))
                    }
                    .frame(height: 7)
                }
                .frame(height: 7)
            }

            HStack {
                Text(snapshot.duration > 0 ? Self.format(snapshot.elapsedTime) : "0:00")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(WidgetPalette.secondaryText(theme))
                Spacer(minLength: 4)
                Text(snapshot.duration > 0 ? Self.format(snapshot.duration) : "0:00")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(WidgetPalette.secondaryText(theme))
            }
        }
    }

    private static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Interactive transport controls matching both the 3-button (`⏮ ⏸ ⏭`)
/// and 5-button (`🔀 ⏮ ⏸ ⏭ 🔁`) widget styles.
struct WidgetPlaybackControlsRow: View {
    let isPlaying: Bool
    let theme: ToffeeWidgetTheme
    var isShuffleEnabled: Bool = false
    var repeatModeRaw: String = "off"
    var includeShuffleRepeat: Bool = false
    var playCircleSize: CGFloat = 38
    var iconSize: CGFloat = 15
    var spacing: CGFloat = 14

    var body: some View {
        HStack(spacing: spacing) {
            if includeShuffleRepeat {
                Button(intent: ToggleShuffleIntent()) {
                    Image(systemName: "shuffle")
                        .font(.system(size: iconSize * 0.86, weight: isShuffleEnabled ? .bold : .medium))
                        .foregroundStyle(isShuffleEnabled ? WidgetPalette.primaryText(theme) : WidgetPalette.secondaryText(theme))
                        .frame(width: 24, height: 28)
                }
                .buttonStyle(.plain)
            }

            Button(intent: PreviousTrackIntent()) {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(theme))
                    .frame(width: 26, height: 30)
            }
            .buttonStyle(.plain)

            if AppGroupConfig.isAppGroupEnabled {
                Button(intent: TogglePlayPauseIntent(value: !isPlaying)) {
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
                Image(systemName: "forward.end.fill")
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(theme))
                    .frame(width: 26, height: 30)
            }
            .buttonStyle(.plain)

            if includeShuffleRepeat {
                Button(intent: ToggleRepeatIntent()) {
                    Image(systemName: repeatModeRaw == "one" ? "repeat.1" : "repeat")
                        .font(.system(size: iconSize * 0.86, weight: repeatModeRaw == "off" ? .medium : .bold))
                        .foregroundStyle(repeatModeRaw == "off" ? WidgetPalette.secondaryText(theme) : WidgetPalette.primaryText(theme))
                        .frame(width: 24, height: 28)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var playPauseCircle: some View {
        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: playCircleSize * 0.42, weight: .bold))
            .foregroundStyle(WidgetPalette.playCircleIcon(theme))
            .offset(x: isPlaying ? 0 : 1)
            .frame(width: playCircleSize, height: playCircleSize)
            .background(WidgetPalette.playCircleFill(theme), in: Circle())
    }
}

/// Renders the exact Toffee mascot pose asset for each theme with ambient notes / Zzz accents.
struct WidgetToffeePoseView: View {
    let theme: ToffeeWidgetTheme
    var frameIndex: Int = 0
    var compact: Bool = false

    private var imageName: String {
        switch theme {
        case .singingDark:
            return frameIndex.isMultiple(of: 2) ? "ToffeeSinging" : "ToffeeMascot"
        case .sleepyDark:
            return "ToffeeSleeping"
        case .cozyPaper:
            return "ToffeeCozySinging"
        case .dreamingDark:
            return "ToffeeDreaming"
        }
    }

    private var subtleTilt: Double {
        guard frameIndex > 0 else { return 0 }
        switch frameIndex % 4 {
        case 1: return 4.5
        case 3: return -4.5
        default: return 0
        }
    }

    var body: some View {
        ZStack {
            Image(imageName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .rotationEffect(.degrees(subtleTilt), anchor: .bottom)
                .animation(.spring(response: 0.45, dampingFraction: 0.72), value: frameIndex)

            if theme == .sleepyDark {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Z")
                        .font(.system(size: compact ? 11 : 13, weight: .bold, design: .rounded))
                        .offset(x: 6)
                    Text("z")
                        .font(.system(size: compact ? 9 : 11, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(WidgetPalette.secondaryText(theme).opacity(0.85))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, compact ? 4 : 8)
                .padding(.trailing, compact ? 10 : 18)
            } else if theme == .cozyPaper {
                Image(systemName: "heart.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(Color(red: 0.78, green: 0.56, blue: 0.52).opacity(0.65))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 10)
                    .padding(.trailing, 8)
            }
        }
    }
}

/// Delicate dark-mode sakura blossom twigs & curved dusk backdrop matching Dreaming Toffee.
struct WidgetSakuraBackdrop: View {
    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color.white.opacity(0.04))
                .frame(width: 240, height: 150)
                .offset(x: 90, y: 58)

            // Upper-right delicate cherry blossom branch
            GeometryReader { proxy in
                let w = proxy.size.width
                Path { path in
                    path.move(to: CGPoint(x: w + 4, y: 12))
                    path.addQuadCurve(
                        to: CGPoint(x: w - 66, y: 30),
                        control: CGPoint(x: w - 26, y: 14)
                    )
                    path.move(to: CGPoint(x: w - 22, y: 18))
                    path.addQuadCurve(
                        to: CGPoint(x: w - 46, y: 46),
                        control: CGPoint(x: w - 32, y: 34)
                    )
                }
                .stroke(Color(red: 0.45, green: 0.35, blue: 0.33).opacity(0.65), lineWidth: 1.5)

                SakuraBlossomCluster(point: CGPoint(x: w - 18, y: 16), scale: 1.0)
                SakuraBlossomCluster(point: CGPoint(x: w - 40, y: 24), scale: 0.82)
                SakuraBlossomCluster(point: CGPoint(x: w - 58, y: 34), scale: 0.72)
                SakuraBlossomCluster(point: CGPoint(x: w - 16, y: 40), scale: 0.76)

                // Subtle floating petal
                Ellipse()
                    .fill(Color(red: 0.88, green: 0.71, blue: 0.72).opacity(0.55))
                    .frame(width: 5, height: 3)
                    .rotationEffect(.degrees(-25))
                    .position(x: w - 30, y: 74)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct SakuraBlossomCluster: View {
    let point: CGPoint
    var scale: CGFloat = 1.0

    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { idx in
                Capsule()
                    .fill(Color(red: 0.90, green: 0.74, blue: 0.74).opacity(0.72))
                    .frame(width: 5 * scale, height: 8 * scale)
                    .offset(y: -4.5 * scale)
                    .rotationEffect(.degrees(Double(idx) * 72.0))
            }
            Circle()
                .fill(Color(red: 0.95, green: 0.85, blue: 0.76).opacity(0.9))
                .frame(width: 3 * scale, height: 3 * scale)
        }
        .position(point)
    }
}

/// Optional album artwork badge used on Large widget or fallback icon.
struct WidgetVinylDiscGraphic: View {
    let artworkData: Data?
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(Color(red: 0.078, green: 0.078, blue: 0.078))
            if let artworkData, let uiImage = UIImage(data: artworkData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: diameter * 0.86, height: diameter * 0.86)
                    .clipShape(Circle())
            } else {
                Image("ToffeeSinging")
                    .resizable()
                    .scaledToFit()
                    .frame(width: diameter * 0.86, height: diameter * 0.86)
            }
        }
        .frame(width: diameter, height: diameter)
    }
}

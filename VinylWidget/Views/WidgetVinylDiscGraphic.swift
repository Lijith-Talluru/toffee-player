import SwiftUI
import UIKit

/// Static vinyl record graphic optimized for WidgetKit rendering in both Light and Dark modes.
struct WidgetVinylDiscGraphic: View {
    let artworkData: Data?
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.067, green: 0.067, blue: 0.067))

            ForEach(0..<10, id: \.self) { index in
                let inset = diameter * (0.045 + CGFloat(index) * 0.026)
                Circle()
                    .strokeBorder(
                        Color.white.opacity(index.isMultiple(of: 3) ? 0.11 : 0.045),
                        lineWidth: 0.7
                    )
                    .padding(inset)
            }

            Circle()
                .fill(
                    AngularGradient(
                        stops: [
                            .init(color: .clear, location: 0.00),
                            .init(color: .white.opacity(0.10), location: 0.11),
                            .init(color: .clear, location: 0.24),
                            .init(color: .clear, location: 0.50),
                            .init(color: .white.opacity(0.08), location: 0.62),
                            .init(color: .clear, location: 0.75),
                            .init(color: .clear, location: 1.00),
                        ],
                        center: .center
                    )
                )

            centerArtwork
                .frame(width: diameter * 0.42, height: diameter * 0.42)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Color.black.opacity(0.45), lineWidth: 1.5)
                }

            Circle()
                .fill(Color(red: 0.82, green: 0.79, blue: 0.74))
                .frame(width: diameter * 0.065, height: diameter * 0.065)
                .overlay {
                    Circle()
                        .fill(Color(red: 0.067, green: 0.067, blue: 0.067))
                        .frame(width: diameter * 0.032, height: diameter * 0.032)
                }
        }
        .frame(width: diameter, height: diameter)
        .overlay {
            Circle()
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
        }
    }

    @ViewBuilder
    private var centerArtwork: some View {
        if let artworkData, let uiImage = UIImage(data: artworkData) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            Image("ToffeeMascot")
                .resizable()
                .scaledToFill()
        }
    }
}

/// Square album sleeve featuring Singing Toffee mascot as hero when no cover art exists,
/// or crisp album art paired with a Singing Toffee companion badge when active.
struct WidgetAlbumSleeveView: View {
    @Environment(\.colorScheme) private var colorScheme
    let artworkData: Data?
    let size: CGFloat
    var cornerRadius: CGFloat = 12
    var showCompanionBadge: Bool = true
    var preferSingingMascot: Bool = true
    var frameIndex: Int = 0

    private var mascotImageName: String {
        if preferSingingMascot {
            return frameIndex.isMultiple(of: 2) ? "ToffeeSinging" : "ToffeeMascot"
        }
        return "ToffeeMascot"
    }

    private var grooveTiltDegrees: Double {
        switch frameIndex % 4 {
        case 1: return 4.0
        case 3: return -4.0
        default: return 0.0
        }
    }

    private var grooveLiftOffset: CGFloat {
        frameIndex.isMultiple(of: 2) ? -1.5 : 1.0
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let artworkData, let uiImage = UIImage(data: artworkData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        colorScheme == .dark
                            ? Color(red: 0.133, green: 0.133, blue: 0.133)
                            : Color(red: 0.980, green: 0.969, blue: 0.945)
                        Image(mascotImageName)
                            .resizable()
                            .scaledToFit()
                            .padding(size * 0.04)
                            .rotationEffect(.degrees(grooveTiltDegrees), anchor: .bottom)
                            .offset(y: grooveLiftOffset)
                            .animation(.spring(response: 0.45, dampingFraction: 0.72), value: frameIndex)
                    }
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.14) : Color(red: 0.102, green: 0.094, blue: 0.082).opacity(0.14),
                        lineWidth: 1
                    )
            }

            if showCompanionBadge, artworkData != nil {
                Image(mascotImageName)
                    .resizable()
                    .scaledToFit()
                    .padding(3)
                    .frame(width: max(26, size * 0.40), height: max(26, size * 0.40))
                    .rotationEffect(.degrees(grooveTiltDegrees), anchor: .bottom)
                    .offset(y: grooveLiftOffset)
                    .animation(.spring(response: 0.45, dampingFraction: 0.72), value: frameIndex)
                    .background(
                        colorScheme == .dark ? Color(red: 0.11, green: 0.11, blue: 0.11) : Color(red: 0.980, green: 0.969, blue: 0.945),
                        in: Circle()
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(
                                colorScheme == .dark ? Color(red: 0.067, green: 0.067, blue: 0.067) : Color(red: 0.953, green: 0.929, blue: 0.886),
                                lineWidth: 2
                            )
                    }
                    .offset(x: 4, y: 4)
            }
        }
    }
}

/// Live-updating playback progress & elapsed/total status bar for Home Screen widgets.
struct WidgetMusicStatusBar: View {
    @Environment(\.colorScheme) private var colorScheme
    let snapshot: WidgetPlaybackSnapshot
    var showTimestamps: Bool = true
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 3 : 5) {
            if let interval = snapshot.timerInterval {
                ProgressView(timerInterval: interval, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(WidgetPalette.accent(colorScheme))
            } else {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(WidgetPalette.controlBackground(colorScheme))
                            .frame(height: compact ? 3 : 4)
                        Capsule()
                            .fill(WidgetPalette.accent(colorScheme))
                            .frame(width: proxy.size.width * snapshot.progressFraction, height: compact ? 3 : 4)
                    }
                }
                .frame(height: compact ? 3 : 4)
            }

            if showTimestamps {
                HStack {
                    Text(snapshot.duration > 0 ? Self.format(snapshot.elapsedTime) : "0:00")
                        .font(.system(size: compact ? 9 : 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    Spacer(minLength: 4)
                    Text(snapshot.duration > 0 ? Self.format(snapshot.duration) : "OFFLINE")
                        .font(.system(size: compact ? 9 : 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                }
            }
        }
    }

    private static func format(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

/// Interactive transport controls (`Previous`, `Play/Pause`, `Next`) shared across widgets.
/// Uses `SetValueIntent` when App Groups is enabled, and `ToggleWidgetPlaybackIntent` on
/// Personal Team builds so background play/pause still toggles reliably.
struct WidgetPlaybackControlsRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let isPlaying: Bool
    var buttonSize: CGFloat = 32
    var playButtonSize: CGFloat = 36
    var spacing: CGFloat = 10

    var body: some View {
        HStack(spacing: spacing) {
            Button(intent: PreviousTrackIntent()) {
                Image(systemName: "backward.fill")
                    .font(.system(size: buttonSize * 0.42, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .frame(width: buttonSize, height: buttonSize)
                    .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
            }
            .buttonStyle(.plain)

            if AppGroupConfig.isAppGroupEnabled {
                Button(intent: TogglePlayPauseIntent(value: !isPlaying)) {
                    playPauseLabel
                }
                .buttonStyle(.plain)
            } else {
                Button(intent: ToggleWidgetPlaybackIntent()) {
                    playPauseLabel
                }
                .buttonStyle(.plain)
            }

            Button(intent: NextTrackIntent()) {
                Image(systemName: "forward.fill")
                    .font(.system(size: buttonSize * 0.42, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .frame(width: buttonSize, height: buttonSize)
                    .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var playPauseLabel: some View {
        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: playButtonSize * 0.42, weight: .semibold))
            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
            .frame(width: playButtonSize, height: playButtonSize)
            .background(WidgetPalette.accent(colorScheme), in: Circle())
    }
}

enum WidgetPalette {
    static func primaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.973, green: 0.969, blue: 0.953) : Color(red: 0.067, green: 0.067, blue: 0.067)
    }

    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.600, green: 0.600, blue: 0.600) : Color(red: 0.420, green: 0.392, blue: 0.357)
    }

    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.902, green: 0.831, blue: 0.737) : Color(red: 0.490, green: 0.353, blue: 0.243)
    }

    static func controlBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color(red: 0.102, green: 0.094, blue: 0.082).opacity(0.08)
    }
}

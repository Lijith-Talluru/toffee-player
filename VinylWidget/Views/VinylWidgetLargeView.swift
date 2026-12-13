import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetLargeView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    private var showsLiveControls: Bool {
        AppGroupConfig.isAppGroupEnabled && !entry.snapshot.isEmpty
    }

    private var progressFraction: Double {
        guard entry.snapshot.duration > 0 else { return 0 }
        return min(max(entry.snapshot.elapsedTime / entry.snapshot.duration, 0), 1)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(entry.snapshot.isPlaying ? "NOW LISTENING" : "TOFFEE PLAYER")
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

            // Happy Toffee or Album Sleeve hero
            WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 170, cornerRadius: 16)

            VStack(spacing: 3) {
                Text(entry.snapshot.isEmpty ? "Quiet Listening" : entry.snapshot.title)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.isEmpty ? "Tap to spin your music with Toffee" : entry.snapshot.artist)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }

            if showsLiveControls {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(WidgetPalette.controlBackground(colorScheme))
                            .frame(height: 3)
                        Capsule()
                            .fill(WidgetPalette.accent(colorScheme))
                            .frame(width: proxy.size.width * progressFraction, height: 3)
                    }
                }
                .frame(height: 3)

                HStack(spacing: 22) {
                    Button(intent: PreviousTrackIntent()) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                            .frame(width: 38, height: 38)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                        Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                            .frame(width: 46, height: 46)
                            .background(WidgetPalette.accent(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: NextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                            .frame(width: 38, height: 38)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Open Toffee Player")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(WidgetPalette.accent(colorScheme), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

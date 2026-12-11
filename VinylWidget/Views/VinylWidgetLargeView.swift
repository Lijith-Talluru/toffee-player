import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetLargeView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    private var progressFraction: Double {
        guard entry.snapshot.duration > 0 else { return 0 }
        return min(max(entry.snapshot.elapsedTime / entry.snapshot.duration, 0), 1)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(entry.snapshot.isPlaying ? "NOW SPINNING" : "ON DECK")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))
                Spacer()
                if let album = entry.snapshot.albumTitle, !album.isEmpty {
                    Text(album)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .lineLimit(1)
                }
            }

            // Centered vinyl disc & album sleeve hero
            ZStack(alignment: .leading) {
                WidgetVinylDiscGraphic(artworkData: entry.artworkData, diameter: 162)
                    .offset(x: 56)
                WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 162, cornerRadius: 14)
            }
            .frame(width: 218, height: 162, alignment: .leading)

            VStack(spacing: 3) {
                Text(entry.snapshot.title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.artist)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }

            // Static snapshot progress indicator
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
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

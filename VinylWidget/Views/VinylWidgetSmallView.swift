import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetSmallView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    private var showsLiveControls: Bool {
        AppGroupConfig.isAppGroupEnabled && !entry.snapshot.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 70, cornerRadius: 12)

                Spacer(minLength: 4)

                if showsLiveControls {
                    Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                        Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                            .frame(width: 30, height: 30)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .frame(width: 26, height: 26)
                        .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                }
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.snapshot.isPlaying ? "LISTENING" : "TOFFEE PLAYER")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))

                Text(entry.snapshot.isEmpty ? "Quiet Listening" : entry.snapshot.title)
                    .font(.system(size: 14, weight: .semibold, design: .serif))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.isEmpty ? "Tap to open player" : entry.snapshot.artist)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

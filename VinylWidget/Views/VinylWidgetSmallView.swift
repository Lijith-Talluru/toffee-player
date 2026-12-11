import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetSmallView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                ZStack(alignment: .leading) {
                    WidgetVinylDiscGraphic(artworkData: entry.artworkData, diameter: 68)
                        .offset(x: 20)
                    WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 68, cornerRadius: 10)
                }
                .frame(width: 88, height: 68, alignment: .leading)

                Spacer(minLength: 4)

                Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                    Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                        .frame(width: 30, height: 30)
                        .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.snapshot.isPlaying ? "SPINNING" : "VINYL")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))

                Text(entry.snapshot.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                    .lineLimit(1)

                Text(entry.snapshot.artist)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

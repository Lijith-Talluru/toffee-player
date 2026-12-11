import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetMediumView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    var body: some View {
        HStack(spacing: 14) {
            // Signature MD Vinyl sleeve + emerging disc
            ZStack(alignment: .leading) {
                WidgetVinylDiscGraphic(artworkData: entry.artworkData, diameter: 108)
                    .offset(x: 34)
                WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 108, cornerRadius: 12)
            }
            .frame(width: 142, height: 108, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.snapshot.isPlaying ? "NOW SPINNING" : "ON DECK")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.3)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                        .lineLimit(1)

                    Text(entry.snapshot.artist)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 10) {
                    Button(intent: PreviousTrackIntent()) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                            .frame(width: 32, height: 32)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: TogglePlayPauseIntent(value: !entry.snapshot.isPlaying)) {
                        Image(systemName: entry.snapshot.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                            .frame(width: 36, height: 36)
                            .background(WidgetPalette.accent(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: NextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                            .frame(width: 32, height: 32)
                            .background(WidgetPalette.controlBackground(colorScheme), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

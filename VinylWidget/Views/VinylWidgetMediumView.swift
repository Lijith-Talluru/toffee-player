import AppIntents
import SwiftUI
import WidgetKit

struct VinylWidgetMediumView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: VinylTimelineEntry

    private var showsLiveControls: Bool {
        AppGroupConfig.isAppGroupEnabled && !entry.snapshot.isEmpty
    }

    var body: some View {
        HStack(spacing: 16) {
            WidgetAlbumSleeveView(artworkData: entry.artworkData, size: 112, cornerRadius: 14)

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.snapshot.isPlaying ? "NOW LISTENING" : "TOFFEE PLAYER")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(WidgetPalette.accent(colorScheme))

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.isEmpty ? "Quiet Paper Music" : entry.snapshot.title)
                        .font(.system(size: 16, weight: .semibold, design: .serif))
                        .foregroundStyle(WidgetPalette.primaryText(colorScheme))
                        .lineLimit(1)

                    Text(entry.snapshot.isEmpty ? "Tap to open your library" : entry.snapshot.artist)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(WidgetPalette.secondaryText(colorScheme))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if showsLiveControls {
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
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Open Toffee Player")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(WidgetPalette.accent(colorScheme), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

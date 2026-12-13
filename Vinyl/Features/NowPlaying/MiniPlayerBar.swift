import SwiftUI

/// Matte monochromatic mini-player docked above the bottom tab bar.
struct MiniPlayerBar: View {
    let snapshot: PlaybackStateSnapshot
    let onTapBar: () -> Void
    let onTogglePlayPause: () -> Void
    let onSkipNext: () -> Void

    var body: some View {
        if let track = snapshot.currentTrack {
            HStack(spacing: ToffeeTheme.Spacing.md) {
                ArtworkView(
                    artwork: track.artwork,
                    mediaPersistentID: track.mediaPersistentID,
                    localArtworkFileName: track.localArtworkFileName,
                    title: track.title,
                    size: 40,
                    cornerRadius: ToffeeTheme.Radius.sm,
                    showVinylPlaceholder: true
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .lineLimit(1)
                    Text(track.artistName)
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                HStack(spacing: ToffeeTheme.Spacing.sm) {
                    Button(action: onTogglePlayPause) {
                        Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(snapshot.isPlaying ? "Pause" : "Play")

                    Button(action: onSkipNext) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Next track")
                }
            }
            .padding(.horizontal, ToffeeTheme.Spacing.md)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                    .fill(ToffeeTheme.Colors.cardSurface)
                    .overlay {
                        RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                            .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
            )
            .contentShape(Rectangle())
            .onTapGesture(perform: onTapBar)
            .gesture(
                DragGesture(minimumDistance: 16)
                    .onEnded { value in
                        if value.translation.height < -24 {
                            onTapBar()
                        }
                    }
            )
            .padding(.horizontal, ToffeeTheme.Spacing.md)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

#if DEBUG
#Preview {
    VStack {
        Spacer()
        MiniPlayerBar(
            snapshot: PreviewFixtures.activePlayback,
            onTapBar: {},
            onTogglePlayPause: {},
            onSkipNext: {}
        )
    }
    .padding(.bottom, 16)
    .background(ToffeeTheme.Colors.background)
}
#endif

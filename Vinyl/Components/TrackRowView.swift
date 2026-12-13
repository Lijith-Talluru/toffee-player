import SwiftUI

/// Minimalist matte track row with context menu for queue & playlist actions.
struct TrackRowView: View {
    let track: TrackItem
    var trackNumber: Int? = nil
    var isCurrentTrack: Bool = false
    var isPlaying: Bool = false
    var showArtwork: Bool = true
    var onTap: () -> Void
    var onAddToPlaylist: (() -> Void)? = nil
    var onMoveToPlaylist: (() -> Void)? = nil
    var onPlayNext: (() -> Void)? = nil
    var onAddToQueue: (() -> Void)? = nil

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: ToffeeTheme.Spacing.md) {
                if showArtwork {
                    ArtworkView(
                        artwork: track.artwork,
                        mediaPersistentID: track.mediaPersistentID,
                        localArtworkFileName: track.localArtworkFileName,
                        title: track.title,
                        size: 48,
                        cornerRadius: ToffeeTheme.Radius.sm
                    )
                } else if let trackNumber {
                    Text("\(trackNumber)")
                        .font(ToffeeTypography.monoTime)
                        .foregroundStyle(isCurrentTrack ? ToffeeTheme.Colors.accent : ToffeeTheme.Colors.secondaryText)
                        .frame(width: 24, alignment: .trailing)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(isCurrentTrack ? ToffeeTheme.Colors.accent : ToffeeTheme.Colors.primaryText)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if isCurrentTrack {
                            Image(systemName: isPlaying ? "waveform" : "pause.fill")
                                .font(.caption2)
                                .foregroundStyle(ToffeeTheme.Colors.accent)
                        }
                        Text(track.artistName)
                            .font(ToffeeTypography.artistSubtitle)
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                if track.duration > 0 {
                    Text(TimeFormatting.formatDuration(track.duration))
                        .font(ToffeeTypography.monoTime)
                        .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                } else if !track.isPlayable && track.id.hasPrefix("offline:") {
                    Label("Add File", systemImage: "arrow.down.circle")
                        .font(ToffeeTypography.microLabel)
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ToffeeTheme.Colors.elevatedSurface, in: Capsule())
                }

                if let onAddToPlaylist {
                    Button(action: onAddToPlaylist) {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add to playlist")
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .opacity(track.isPlayable ? 1.0 : 0.45)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: onTap) {
                Label("Play Now", systemImage: "play.fill")
            }
            if let onPlayNext {
                Button(action: onPlayNext) {
                    Label("Play Next", systemImage: "text.insert")
                }
            }
            if let onAddToQueue {
                Button(action: onAddToQueue) {
                    Label("Add to Queue", systemImage: "text.append")
                }
            }
            if let onAddToPlaylist {
                Button(action: onAddToPlaylist) {
                    Label("Add to Playlist", systemImage: "plus.square.on.square")
                }
            }
            if let onMoveToPlaylist {
                Button(action: onMoveToPlaylist) {
                    Label("Move to Another Playlist", systemImage: "arrow.right.arrow.left")
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    VStack {
        TrackRowView(track: PreviewFixtures.tracks[0], isCurrentTrack: true, isPlaying: true, onTap: {}, onAddToPlaylist: {})
        TrackRowView(track: PreviewFixtures.tracks[1], isCurrentTrack: false, isPlaying: false, onTap: {}, onAddToPlaylist: {})
    }
    .padding()
    .background(ToffeeTheme.Colors.background)
}
#endif

import SwiftUI
import UIKit

/// Immersive Toffee Player Now Playing screen featuring large album artwork
/// or spinning vinyl record, tactile transport controls, system volume, and queue sheet.
struct NowPlayingView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: NowPlayingViewModel
    @Bindable var preferences: UserPreferences
    var onAddCurrentTrackToPlaylist: ((TrackItem) -> Void)? = nil

    @State private var isShowingQueue = false

    var body: some View {
        let snapshot = viewModel.snapshot
        let track = snapshot.currentTrack

        ZStack {
            ToffeePaperBackground()

            VStack(spacing: ToffeeTheme.Spacing.md) {
                headerBar(track: track)

                Spacer(minLength: 2)

                visualStage(track: track, isPlaying: snapshot.isPlaying)

                Spacer(minLength: 2)

                trackMetadata(track: track)

                ScrubberBar(
                    elapsed: snapshot.elapsedTime,
                    duration: snapshot.duration,
                    onSeek: viewModel.seek(to:)
                )

                transportControls(snapshot: snapshot, hasTrack: track != nil)

                volumeBar

                secondaryUtilityBar(snapshot: snapshot)
            }
            .padding(.horizontal, ToffeeTheme.Spacing.lg)
            .padding(.top, ToffeeTheme.Spacing.sm)
            .padding(.bottom, ToffeeTheme.Spacing.lg)
        }
        .sheet(isPresented: $isShowingQueue) {
            QueueSheetView(viewModel: viewModel)
        }
        .sensoryFeedback(
            .impact(weight: .light),
            trigger: preferences.hapticsEnabled ? snapshot.isPlaying : false
        )
        .sensoryFeedback(
            .selection,
            trigger: preferences.hapticsEnabled ? (track?.id ?? "") : ""
        )
    }

    private func headerBar(track: TrackItem?) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    .frame(width: 36, height: 36)
            }

            Spacer()

            // Minimal toggle between Singing Toffee, Album Sleeve & Vinyl Disc
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    switch preferences.nowPlayingStyle {
                    case .toffeeMascot:
                        preferences.nowPlayingStyle = .albumArtwork
                    case .albumArtwork:
                        preferences.nowPlayingStyle = .vinylDisc
                    case .vinylDisc:
                        preferences.nowPlayingStyle = .toffeeMascot
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: styleIconName(preferences.nowPlayingStyle))
                        .font(.caption)
                    Text(styleLabel(preferences.nowPlayingStyle))
                        .font(ToffeeTypography.microLabel)
                        .tracking(1.4)
                }
                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(ToffeeTheme.Colors.elevatedSurface, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 0.75)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            if let track, let onAddCurrentTrackToPlaylist {
                Button {
                    onAddCurrentTrackToPlaylist(track)
                } label: {
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Add to playlist")
            } else {
                Color.clear.frame(width: 36, height: 36)
            }
        }
    }

    private func visualStage(track: TrackItem?, isPlaying: Bool) -> some View {
        GeometryReader { proxy in
            let maxSide = min(proxy.size.width - 16, proxy.size.height, 320)
            let stageSize = max(210, maxSide)

            Group {
                switch preferences.nowPlayingStyle {
                case .toffeeMascot:
                    ZStack(alignment: .bottomTrailing) {
                        ZStack {
                            Circle()
                                .fill(ToffeeTheme.Colors.cardSurface)
                                .frame(width: stageSize * 0.90, height: stageSize * 0.90)
                                .overlay {
                                    Circle()
                                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                                }
                                .shadow(color: .black.opacity(isPlaying ? 0.12 : 0.06), radius: isPlaying ? 18 : 8, y: 6)

                            ToffeeRiveMascotView(
                                snapshot: viewModel.snapshot,
                                preferredMode: preferences.mascotMode == .automatic ? .singing : preferences.mascotMode,
                                context: .standard,
                                size: stageSize * 0.84,
                                fallbackStyle: .hero(size: stageSize * 0.84, includeWordmark: false)
                            )
                        }

                        if let track {
                            ArtworkView(
                                artwork: track.artwork,
                                mediaPersistentID: track.mediaPersistentID,
                                localArtworkFileName: track.localArtworkFileName,
                                title: track.title,
                                size: 68,
                                cornerRadius: ToffeeTheme.Radius.md,
                                showVinylPlaceholder: true
                            )
                            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                            .offset(x: -4, y: -4)
                        }
                    }
                    .frame(width: stageSize, height: stageSize)
                case .vinylDisc:
                    VinylDiscView(
                        artwork: track?.artwork,
                        mediaPersistentID: track?.mediaPersistentID,
                        localArtworkFileName: track?.localArtworkFileName,
                        trackID: track?.id ?? "none",
                        trackTitle: track?.title ?? "No Record Loaded",
                        isPlaying: isPlaying,
                        diameter: stageSize,
                        showTonearm: true
                    )
                case .albumArtwork:
                    ArtworkView(
                        artwork: track?.artwork,
                        mediaPersistentID: track?.mediaPersistentID,
                        localArtworkFileName: track?.localArtworkFileName,
                        title: track?.title ?? "Toffee Player",
                        size: stageSize * 0.94,
                        cornerRadius: ToffeeTheme.Radius.lg,
                        showVinylPlaceholder: true
                    )
                    .scaleEffect(isPlaying ? 1.0 : 0.94)
                    .shadow(color: .black.opacity(isPlaying ? 0.24 : 0.12), radius: isPlaying ? 20 : 10, y: 8)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isPlaying)
                    .id(track?.id ?? "none")
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 220, maxHeight: 330)
    }

    private func trackMetadata(track: TrackItem?) -> some View {
        VStack(spacing: 4) {
            Text(track?.title ?? "Select a Song")
                .font(ToffeeTypography.trackTitleLarge)
                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                .lineLimit(1)
                .multilineTextAlignment(.center)

            Text(metadataSubtitle(for: track))
                .font(ToffeeTypography.artistSubtitle)
                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                .lineLimit(1)
        }
        .id(track?.id ?? "empty-meta")
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.25), value: track?.id)
        .frame(maxWidth: .infinity)
    }

    private func metadataSubtitle(for track: TrackItem?) -> String {
        guard let track else { return "Choose music from Home or Library" }
        if let album = track.albumTitle, !album.isEmpty {
            return "\(track.artistName) — \(album)"
        }
        return track.artistName
    }

    private func transportControls(snapshot: PlaybackStateSnapshot, hasTrack: Bool) -> some View {
        HStack(spacing: ToffeeTheme.Spacing.xl) {
            Button(action: viewModel.skipToPrevious) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(hasTrack ? ToffeeTheme.Colors.primaryText : ToffeeTheme.Colors.tertiaryText)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(TactileControlButtonStyle())
            .disabled(!hasTrack)
            .accessibilityLabel("Previous track")

            Button(action: viewModel.togglePlayPause) {
                ZStack {
                    Circle()
                        .fill(hasTrack ? ToffeeTheme.Colors.accent : ToffeeTheme.Colors.elevatedSurface)
                        .frame(width: 68, height: 68)

                    Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(hasTrack ? ToffeeTheme.Colors.accentContrast : ToffeeTheme.Colors.tertiaryText)
                        .contentTransition(.symbolEffect(.replace))
                        .offset(x: snapshot.isPlaying ? 0 : 2)
                }
            }
            .buttonStyle(TactileControlButtonStyle())
            .disabled(!hasTrack)
            .accessibilityLabel(snapshot.isPlaying ? "Pause" : "Play")

            Button(action: viewModel.skipToNext) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(hasTrack ? ToffeeTheme.Colors.primaryText : ToffeeTheme.Colors.tertiaryText)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(TactileControlButtonStyle())
            .disabled(!hasTrack)
            .accessibilityLabel("Next track")
        }
    }

    private var volumeBar: some View {
        HStack(spacing: ToffeeTheme.Spacing.sm) {
            Image(systemName: "speaker.fill")
                .font(.caption2)
                .foregroundStyle(ToffeeTheme.Colors.tertiaryText)

            SystemVolumeSlider(tintColor: UIColor(ToffeeTheme.Colors.primaryText))
                .frame(height: 28)

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption2)
                .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
        }
        .padding(.horizontal, ToffeeTheme.Spacing.xs)
    }

    private func secondaryUtilityBar(snapshot: PlaybackStateSnapshot) -> some View {
        HStack {
            Button(action: viewModel.toggleShuffle) {
                Image(systemName: "shuffle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(snapshot.isShuffleEnabled ? ToffeeTheme.Colors.accent : ToffeeTheme.Colors.secondaryText)
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel("Shuffle")
            .accessibilityValue(snapshot.isShuffleEnabled ? "On" : "Off")

            Spacer()

            // Subtle reactive Toffee companion menu + Queue button
            HStack(spacing: ToffeeTheme.Spacing.sm) {
                Menu {
                    ForEach(ToffeeMascotMode.allCases) { mode in
                        Button {
                            preferences.mascotMode = mode
                        } label: {
                            if preferences.mascotMode == mode {
                                Label(mode.title, systemImage: "checkmark")
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                } label: {
                    ToffeeRiveMascotView(
                        snapshot: snapshot,
                        preferredMode: preferences.mascotMode,
                        context: .standard,
                        size: 30,
                        fallbackStyle: .badge(size: 30)
                    )
                }
                .accessibilityLabel("Toffee mascot mood")

                Button {
                    isShowingQueue = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 14, weight: .semibold))
                        if snapshot.queueCount > 0 {
                            Text("\(snapshot.queueCount)")
                                .font(ToffeeTypography.monoTime)
                        }
                    }
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(ToffeeTheme.Colors.elevatedSurface, in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 0.75)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open queue")
            }

            Spacer()

            Button(action: viewModel.cycleRepeatMode) {
                Image(systemName: repeatIcon(for: snapshot.repeatMode))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(snapshot.repeatMode == .off ? ToffeeTheme.Colors.secondaryText : ToffeeTheme.Colors.accent)
                    .frame(width: 44, height: 36)
            }
            .accessibilityLabel("Repeat mode")
            .accessibilityValue(snapshot.repeatMode.rawValue)
        }
    }

    private func styleIconName(_ style: NowPlayingDisplayStyle) -> String {
        switch style {
        case .toffeeMascot: return "music.mic"
        case .albumArtwork: return "square.inset.filled"
        case .vinylDisc: return "opticaldisc"
        }
    }

    private func styleLabel(_ style: NowPlayingDisplayStyle) -> String {
        switch style {
        case .toffeeMascot: return "TOFFEE"
        case .albumArtwork: return "SLEEVE"
        case .vinylDisc: return "VINYL"
        }
    }

    private func repeatIcon(for mode: PlaybackRepeatMode) -> String {
        switch mode {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}

private struct TactileControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.90 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

#if DEBUG
#Preview {
    NowPlayingView(
        viewModel: NowPlayingViewModel(playbackService: PreviewPlaybackService()),
        preferences: UserPreferences(),
        onAddCurrentTrackToPlaylist: { _ in }
    )
}
#endif

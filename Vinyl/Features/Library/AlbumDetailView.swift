import SwiftUI

struct AlbumDetailView: View {
    let album: AlbumItem
    let currentTrackID: String?
    let isPlaying: Bool
    let loadTracks: () async -> [TrackItem]
    let onPlayTrack: (TrackItem, [TrackItem]) -> Void
    let onPlayAlbum: () -> Void
    let onAddTrackToPlaylist: (TrackItem) -> Void
    var onPlayNext: ((TrackItem) -> Void)? = nil
    var onAddToQueue: ((TrackItem) -> Void)? = nil

    @State private var tracks: [TrackItem] = []
    @State private var isLoading = false

    var body: some View {
        List {
            albumHeader
                .listRowBackground(ToffeeTheme.Colors.background)
                .listRowSeparator(.hidden)

            if isLoading && tracks.isEmpty {
                ToffeeRiveMascotView(
                    snapshot: .empty,
                    context: .loading,
                    size: 96,
                    fallbackStyle: .loading
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, ToffeeTheme.Spacing.lg)
                    .listRowBackground(ToffeeTheme.Colors.background)
                    .listRowSeparator(.hidden)
            } else {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                    TrackRowView(
                        track: track,
                        trackNumber: index + 1,
                        isCurrentTrack: track.id == currentTrackID,
                        isPlaying: isPlaying,
                        showArtwork: false,
                        onTap: { onPlayTrack(track, tracks) },
                        onAddToPlaylist: { onAddTrackToPlaylist(track) },
                        onPlayNext: onPlayNext.map { handler in { handler(track) } },
                        onAddToQueue: onAddToQueue.map { handler in { handler(track) } }
                    )
                    .listRowBackground(ToffeeTheme.Colors.background)
                    .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(ToffeePaperBackground())
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
        .task {
            isLoading = true
            tracks = await loadTracks()
            isLoading = false
        }
    }

    private var albumHeader: some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            ArtworkView(
                artwork: album.artwork,
                mediaPersistentID: album.mediaPersistentID,
                localArtworkFileName: album.localArtworkFileName,
                title: album.title,
                size: 224,
                cornerRadius: ToffeeTheme.Radius.lg
            )

            VStack(spacing: 4) {
                Text(album.title)
                    .font(ToffeeTypography.trackTitleLarge)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    .multilineTextAlignment(.center)

                Text(album.artistName)
                    .font(ToffeeTypography.artistSubtitle)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)

                HStack(spacing: 6) {
                    if let year = album.releaseYearText {
                        Text(year)
                    }
                    if album.releaseYearText != nil && (album.trackCount > 0 || !tracks.isEmpty) {
                        Text("·")
                    }
                    let count = album.trackCount > 0 ? album.trackCount : tracks.count
                    if count > 0 {
                        Text("\(count) tracks")
                    }
                }
                .font(ToffeeTypography.caption)
                .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
            }

            Button(action: onPlayAlbum) {
                Label("Play Album", systemImage: "play.fill")
                    .font(ToffeeTypography.trackTitle)
                    .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                    .padding(.horizontal, ToffeeTheme.Spacing.xl)
                    .padding(.vertical, 11)
                    .background(ToffeeTheme.Colors.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, ToffeeTheme.Spacing.md)
    }
}

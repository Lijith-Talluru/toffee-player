import SwiftUI

/// Artist detail page showcasing artist header, popular tracks, and grouped discography albums.
struct ArtistDetailView: View {
    let artist: ArtistItem
    let currentTrackID: String?
    let isPlaying: Bool
    let loadDetail: () async -> ArtistDetailResult
    let onPlayTrack: (TrackItem, [TrackItem]) -> Void
    let onPlayAlbum: (AlbumItem) -> Void
    let onAddTrackToPlaylist: (TrackItem) -> Void
    var onPlayNext: ((TrackItem) -> Void)? = nil
    var onAddToQueue: ((TrackItem) -> Void)? = nil

    @State private var detail = ArtistDetailResult(popularTracks: [], albums: [])
    @State private var isLoading = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: ToffeeTheme.Spacing.xl) {
                headerView

                if isLoading && detail.popularTracks.isEmpty && detail.albums.isEmpty {
                    ToffeeRiveMascotView(
                        snapshot: .empty,
                        context: .loading,
                        size: 96,
                        fallbackStyle: .loading
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, ToffeeTheme.Spacing.xl)
                } else {
                    if !detail.popularTracks.isEmpty {
                        VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                            Text("Popular Tracks")
                                .font(ToffeeTypography.sectionTitle)
                                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                .padding(.horizontal, ToffeeTheme.Spacing.md)

                            VStack(spacing: 0) {
                                ForEach(detail.popularTracks.prefix(8)) { track in
                                    TrackRowView(
                                        track: track,
                                        isCurrentTrack: track.id == currentTrackID,
                                        isPlaying: isPlaying,
                                        onTap: { onPlayTrack(track, detail.popularTracks) },
                                        onAddToPlaylist: { onAddTrackToPlaylist(track) },
                                        onPlayNext: onPlayNext.map { handler in { handler(track) } },
                                        onAddToQueue: onAddToQueue.map { handler in { handler(track) } }
                                    )
                                    .padding(.horizontal, ToffeeTheme.Spacing.md)
                                    Divider()
                                        .overlay(ToffeeTheme.Colors.hairline)
                                        .padding(.leading, ToffeeTheme.Spacing.md)
                                }
                            }
                        }
                    }

                    if !detail.albums.isEmpty {
                        HorizontalShelfSection(title: "Albums & Discography") {
                            ForEach(detail.albums) { album in
                                NavigationLink(value: album) {
                                    VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                                        ArtworkView(
                                            artwork: album.artwork,
                                            mediaPersistentID: album.mediaPersistentID,
                                            localArtworkFileName: album.localArtworkFileName,
                                            title: album.title,
                                            size: 152,
                                            cornerRadius: ToffeeTheme.Radius.md
                                        )
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(album.title)
                                                .font(ToffeeTypography.trackTitle)
                                                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                                .lineLimit(1)
                                            Text(album.releaseYearText ?? "Album")
                                                .font(ToffeeTypography.caption)
                                                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                        }
                                    }
                                    .frame(width: 152)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        onPlayAlbum(album)
                                    } label: {
                                        Label("Play Album", systemImage: "play.fill")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .background(ToffeePaperBackground())
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isLoading = true
            detail = await loadDetail()
            isLoading = false
        }
    }

    private var headerView: some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            ArtworkView(
                artwork: artist.artwork,
                mediaPersistentID: artist.mediaPersistentID,
                localArtworkFileName: artist.localArtworkFileName,
                title: artist.name,
                size: 132,
                cornerRadius: 66,
                showVinylPlaceholder: false
            )

            Text(artist.name)
                .font(ToffeeTypography.trackTitleLarge)
                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                .multilineTextAlignment(.center)

            if let firstTrack = detail.popularTracks.first {
                Button {
                    onPlayTrack(firstTrack, detail.popularTracks)
                } label: {
                    Label("Play Top Tracks", systemImage: "play.fill")
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                        .padding(.horizontal, ToffeeTheme.Spacing.lg)
                        .padding(.vertical, 10)
                        .background(ToffeeTheme.Colors.accent, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, ToffeeTheme.Spacing.md)
    }
}

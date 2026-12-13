import SwiftData
import SwiftUI

struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    @Bindable var preferences: UserPreferences
    @Query(sort: \LocalPlaylist.updatedAt, order: .reverse) private var localPlaylists: [LocalPlaylist]

    @State private var isShowingOfflineManager = false

    let onOpenNowPlaying: () -> Void
    let onOpenLocalPlaylist: (LocalPlaylist) -> Void
    let onOpenSearchTab: () -> Void
    let onOpenLibraryTab: () -> Void
    var onAddTrackToPlaylist: ((TrackItem) -> Void)? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: ToffeeTheme.Spacing.lg) {
                    brandHeader
                        .padding(.horizontal, ToffeeTheme.Spacing.md)

                    Rectangle()
                        .fill(ToffeeTheme.Colors.hairline)
                        .frame(height: 1)
                        .padding(.horizontal, ToffeeTheme.Spacing.md)

                    if viewModel.authorizationState != .authorized {
                        AuthorizationGateView(
                            authorizationState: viewModel.authorizationState,
                            onRequestAuthorization: viewModel.requestAuthorization
                        )
                        .padding(.horizontal, ToffeeTheme.Spacing.md)
                    } else if viewModel.isLoading && viewModel.recentlyAddedAlbums.isEmpty && viewModel.recentlyPlayed.isEmpty && viewModel.favouriteSongs.isEmpty {
                        VStack(spacing: ToffeeTheme.Spacing.sm) {
                            ToffeeRiveMascotView(
                                snapshot: viewModel.currentPlayback,
                                preferredMode: preferences.mascotMode,
                                context: .loading,
                                size: 96,
                                fallbackStyle: .loading
                            )
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, ToffeeTheme.Spacing.xxl)
                    } else {
                        toffeeCompanionCard
                            .padding(.horizontal, ToffeeTheme.Spacing.md)

                        authenticatedShelves
                    }
                }
                .padding(.top, ToffeeTheme.Spacing.sm)
                .padding(.bottom, 108)
            }
            .background(ToffeePaperBackground())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await viewModel.loadDashboard()
            }
            .navigationDestination(for: AlbumItem.self) { album in
                AlbumDetailView(
                    album: album,
                    currentTrackID: viewModel.currentPlayback.currentTrack?.id,
                    isPlaying: viewModel.currentPlayback.isPlaying,
                    loadTracks: { await viewModel.fetchTracks(for: album) },
                    onPlayTrack: { track, tracks in
                        viewModel.playTrack(track, within: tracks)
                    },
                    onPlayAlbum: {
                        viewModel.playAlbum(album)
                    },
                    onAddTrackToPlaylist: { track in
                        onAddTrackToPlaylist?(track)
                    }
                )
            }
            .task {
                await viewModel.loadDashboard()
            }
            .sheet(isPresented: $isShowingOfflineManager) {
                OfflineMusicManagerSheet {
                    Task { await viewModel.loadDashboard() }
                }
            }
        }
    }

    private var brandHeader: some View {
        HStack(alignment: .center, spacing: ToffeeTheme.Spacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Toffee Player")
                    .font(ToffeeTypography.largeTitle)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                Text("QUIET LISTENING · PAPER EDITION")
                    .font(ToffeeTypography.microLabel)
                    .tracking(1.6)
                    .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
            }

            Spacer()

            HStack(spacing: ToffeeTheme.Spacing.sm) {
                Button {
                    isShowingOfflineManager = true
                } label: {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .frame(width: 40, height: 40)
                        .background(ToffeeTheme.Colors.cardSurface, in: RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                                .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                        }
                }
                .accessibilityLabel("Import or download offline music")

                Button(action: onOpenSearchTab) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .frame(width: 40, height: 40)
                        .background(ToffeeTheme.Colors.cardSurface, in: RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                                .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                        }
                }
                .accessibilityLabel("Search library")
            }
        }
        .padding(.top, ToffeeTheme.Spacing.xs)
    }

    private var toffeeCompanionCard: some View {
        let track = viewModel.currentPlayback.currentTrack
        return HStack(spacing: ToffeeTheme.Spacing.md) {
            ToffeeRiveMascotView(
                snapshot: viewModel.currentPlayback,
                preferredMode: preferences.mascotMode,
                context: track == nil ? .onboarding : .standard,
                size: 84,
                fallbackStyle: .badge(size: 84)
            )

            if let track {
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.currentPlayback.isPlaying ? "NOW LISTENING" : "PAUSED")
                        .font(ToffeeTypography.microLabel)
                        .tracking(1.4)
                        .foregroundStyle(ToffeeTheme.Colors.accent)

                    Text(track.title)
                        .font(ToffeeTypography.sectionTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .lineLimit(1)

                    Text(track.artistName)
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                HStack(spacing: ToffeeTheme.Spacing.sm) {
                    Button {
                        viewModel.togglePlayPause()
                    } label: {
                        Image(systemName: viewModel.currentPlayback.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                            .frame(width: 38, height: 38)
                            .background(ToffeeTheme.Colors.accent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(viewModel.currentPlayback.isPlaying ? "Pause" : "Play")
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TOFFEE COMPANION")
                        .font(ToffeeTypography.microLabel)
                        .tracking(1.4)
                        .foregroundStyle(ToffeeTheme.Colors.accent)

                    Text("Offline Shelf Ready")
                        .font(ToffeeTypography.sectionTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)

                    Text("Import MP3/M4A files, direct links, or your favorite tracklist.")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)
            }
        }
        .padding(ToffeeTheme.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                .fill(ToffeeTheme.Colors.cardSurface)
                .overlay {
                    RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                }
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if track != nil {
                onOpenNowPlaying()
            } else if viewModel.favouriteSongs.isEmpty {
                isShowingOfflineManager = true
            } else {
                onOpenLibraryTab()
            }
        }
    }

    @ViewBuilder
    private var authenticatedShelves: some View {
        if preferences.showRecentlyPlayed && !viewModel.recentlyPlayed.isEmpty {
            HorizontalShelfSection(title: "Recently Played") {
                ForEach(viewModel.recentlyPlayed) { track in
                    HomeTrackCard(track: track) {
                        viewModel.playTrack(track, within: viewModel.recentlyPlayed)
                    }
                }
            }
        }

        if !viewModel.recentlyAddedAlbums.isEmpty {
            HorizontalShelfSection(
                title: "Recently Added",
                actionTitle: "Albums",
                action: onOpenLibraryTab
            ) {
                ForEach(viewModel.recentlyAddedAlbums) { album in
                    NavigationLink(value: album) {
                        HomeAlbumCard(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if !viewModel.favouriteAlbums.isEmpty {
            HorizontalShelfSection(title: "Albums") {
                ForEach(viewModel.favouriteAlbums) { album in
                    NavigationLink(value: album) {
                        HomeAlbumCard(album: album)
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        if !localPlaylists.isEmpty || !viewModel.libraryPlaylists.isEmpty {
            HorizontalShelfSection(title: "Playlists") {
                ForEach(localPlaylists) { playlist in
                    HomeLocalPlaylistCard(playlist: playlist) {
                        onOpenLocalPlaylist(playlist)
                    }
                }
                ForEach(viewModel.libraryPlaylists) { playlist in
                    HomePlaylistCard(playlist: playlist) {
                        viewModel.playPlaylist(playlist)
                    }
                }
            }
        }

        if preferences.showFavouriteTracks && !viewModel.favouriteSongs.isEmpty {
            HorizontalShelfSection(title: "Favourite Tracks") {
                ForEach(viewModel.favouriteSongs) { track in
                    HomeTrackCard(track: track) {
                        viewModel.playTrack(track, within: viewModel.favouriteSongs)
                    }
                }
            }
        }

        if !viewModel.isLoading
            && viewModel.recentlyPlayed.isEmpty
            && viewModel.recentlyAddedAlbums.isEmpty
            && viewModel.favouriteAlbums.isEmpty
            && viewModel.favouriteSongs.isEmpty
            && viewModel.libraryPlaylists.isEmpty
            && localPlaylists.isEmpty {
            emptyLibraryState
                .padding(.horizontal, ToffeeTheme.Spacing.md)
        }
    }

    private var emptyLibraryState: some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            Text("Your Shelf Is Ready For Offline Music")
                .font(ToffeeTypography.sectionTitle)
                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                .multilineTextAlignment(.center)
            Text("Import MP3, M4A, FLAC, or WAV files from Files / iCloud Drive, download direct audio links, or paste your favorite tracklist to build starter playlists.")
                .font(ToffeeTypography.caption)
                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, ToffeeTheme.Spacing.sm)

            Button("Add Offline Music") {
                isShowingOfflineManager = true
            }
            .font(ToffeeTypography.trackTitle)
            .foregroundStyle(ToffeeTheme.Colors.accentContrast)
            .padding(.horizontal, ToffeeTheme.Spacing.lg)
            .padding(.vertical, 10)
            .background(ToffeeTheme.Colors.accent, in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(ToffeeTheme.Spacing.lg)
        .background(
            RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                .fill(ToffeeTheme.Colors.cardSurface)
                .overlay {
                    RoundedRectangle(cornerRadius: ToffeeTheme.Radius.md, style: .continuous)
                        .strokeBorder(ToffeeTheme.Colors.hairline, lineWidth: 1)
                }
        )
    }
}

private struct HomeTrackCard: View {
    let track: TrackItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                ArtworkView(
                    artwork: track.artwork,
                    mediaPersistentID: track.mediaPersistentID,
                    localArtworkFileName: track.localArtworkFileName,
                    title: track.title,
                    size: 144,
                    cornerRadius: ToffeeTheme.Radius.md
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
            }
            .frame(width: 144)
        }
        .buttonStyle(.plain)
    }
}

private struct HomeAlbumCard: View {
    let album: AlbumItem

    var body: some View {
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
                Text(album.artistName)
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(width: 152)
    }
}

private struct HomePlaylistCard: View {
    let playlist: PlaylistItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                ArtworkView(
                    artwork: playlist.artwork,
                    mediaPersistentID: playlist.mediaPersistentID,
                    title: playlist.name,
                    size: 144,
                    cornerRadius: ToffeeTheme.Radius.md
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.name)
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .lineLimit(1)
                    Text("Apple Music")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                }
            }
            .frame(width: 144)
        }
        .buttonStyle(.plain)
    }
}

private struct HomeLocalPlaylistCard: View {
    let playlist: LocalPlaylist
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                ArtworkView(
                    artwork: nil,
                    imageData: playlist.customArtworkData,
                    title: playlist.name,
                    size: 144,
                    cornerRadius: ToffeeTheme.Radius.md
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.name)
                        .font(ToffeeTypography.trackTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                        .lineLimit(1)
                    Text("\(playlist.tracks.count) tracks")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                }
            }
            .frame(width: 144)
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
#Preview {
    HomeView(
        viewModel: HomeViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        ),
        preferences: UserPreferences(),
        onOpenNowPlaying: {},
        onOpenLocalPlaylist: { _ in },
        onOpenSearchTab: {},
        onOpenLibraryTab: {}
    )
    .modelContainer(try! PersistenceController.makeContainer(inMemory: true))
}
#endif

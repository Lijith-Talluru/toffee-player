import SwiftUI

struct SearchView: View {
    @Bindable var viewModel: SearchViewModel
    @Bindable var preferences: UserPreferences
    let onAddTrackToPlaylist: (TrackItem) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                scopeBar

                if viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    emptyAndHistoryView
                } else if viewModel.isSearching && viewModel.results.isEmpty {
                    ToffeeRiveMascotView(
                        snapshot: .empty,
                        context: .loading,
                        size: 96,
                        fallbackStyle: .loading
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.results.isEmpty {
                    noResultsPrompt
                } else {
                    resultsList
                }
            }
            .background(ToffeePaperBackground())
            .navigationTitle("Search")
            .searchable(
                text: Binding(
                    get: { viewModel.query },
                    set: { viewModel.updateQuery($0) }
                ),
                prompt: "Songs, albums, artists, playlists"
            )
            .onSubmit(of: .search) {
                preferences.recordSearchQuery(viewModel.query)
            }
            .navigationDestination(for: AlbumItem.self) { album in
                AlbumDetailView(
                    album: album,
                    currentTrackID: viewModel.currentTrackID,
                    isPlaying: viewModel.isPlaying,
                    loadTracks: { await viewModel.fetchTracks(for: album) },
                    onPlayTrack: { track, _ in viewModel.playTrack(track) },
                    onPlayAlbum: { viewModel.playAlbum(album) },
                    onAddTrackToPlaylist: onAddTrackToPlaylist,
                    onPlayNext: { viewModel.enqueueNext($0) },
                    onAddToQueue: { viewModel.enqueueLater($0) }
                )
            }
            .navigationDestination(for: ArtistItem.self) { artist in
                ArtistDetailView(
                    artist: artist,
                    currentTrackID: viewModel.currentTrackID,
                    isPlaying: viewModel.isPlaying,
                    loadDetail: { await viewModel.fetchDetail(for: artist) },
                    onPlayTrack: { track, _ in viewModel.playTrack(track) },
                    onPlayAlbum: { viewModel.playAlbum($0) },
                    onAddTrackToPlaylist: onAddTrackToPlaylist,
                    onPlayNext: { viewModel.enqueueNext($0) },
                    onAddToQueue: { viewModel.enqueueLater($0) }
                )
            }
        }
    }

    private var scopeBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: ToffeeTheme.Spacing.sm) {
                ForEach(SearchScope.allCases) { scope in
                    Button {
                        viewModel.scope = scope
                    } label: {
                        Text(scope.rawValue)
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(
                                viewModel.scope == scope
                                    ? ToffeeTheme.Colors.accentContrast
                                    : ToffeeTheme.Colors.secondaryText
                            )
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(
                                        viewModel.scope == scope
                                            ? ToffeeTheme.Colors.accent
                                            : ToffeeTheme.Colors.elevatedSurface
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, ToffeeTheme.Spacing.md)
            .padding(.vertical, ToffeeTheme.Spacing.sm)
        }
    }

    private var resultsList: some View {
        List {
            if shouldShow(.songs) && !viewModel.results.songs.isEmpty {
                Section("Songs") {
                    ForEach(viewModel.results.songs) { track in
                        TrackRowView(
                            track: track,
                            isCurrentTrack: track.id == viewModel.currentTrackID,
                            isPlaying: viewModel.isPlaying,
                            onTap: {
                                preferences.recordSearchQuery(viewModel.query)
                                viewModel.playTrack(track)
                            },
                            onAddToPlaylist: { onAddTrackToPlaylist(track) },
                            onPlayNext: { viewModel.enqueueNext(track) },
                            onAddToQueue: { viewModel.enqueueLater(track) }
                        )
                        .listRowBackground(ToffeeTheme.Colors.background)
                        .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    }
                }
            }

            if shouldShow(.albums) && !viewModel.results.albums.isEmpty {
                Section("Albums") {
                    ForEach(viewModel.results.albums) { album in
                        NavigationLink(value: album) {
                            HStack(spacing: ToffeeTheme.Spacing.md) {
                                ArtworkView(
                                    artwork: album.artwork,
                                    mediaPersistentID: album.mediaPersistentID,
                                    localArtworkFileName: album.localArtworkFileName,
                                    title: album.title,
                                    size: 48
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(album.title)
                                        .font(ToffeeTypography.trackTitle)
                                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                    Text(album.artistName)
                                        .font(ToffeeTypography.caption)
                                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                }
                            }
                        }
                        .listRowBackground(ToffeeTheme.Colors.background)
                        .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    }
                }
            }

            if shouldShow(.artists) && !viewModel.results.artists.isEmpty {
                Section("Artists") {
                    ForEach(viewModel.results.artists) { artist in
                        NavigationLink(value: artist) {
                            HStack(spacing: ToffeeTheme.Spacing.md) {
                                ArtworkView(
                                    artwork: artist.artwork,
                                    mediaPersistentID: artist.mediaPersistentID,
                                    localArtworkFileName: artist.localArtworkFileName,
                                    title: artist.name,
                                    size: 44,
                                    cornerRadius: 22,
                                    showVinylPlaceholder: false
                                )
                                Text(artist.name)
                                    .font(ToffeeTypography.trackTitle)
                                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            }
                        }
                        .listRowBackground(ToffeeTheme.Colors.background)
                        .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    }
                }
            }

            if shouldShow(.playlists) && !viewModel.results.playlists.isEmpty {
                Section("Playlists") {
                    ForEach(viewModel.results.playlists) { playlist in
                        Button {
                            preferences.recordSearchQuery(viewModel.query)
                            viewModel.playPlaylist(playlist)
                        } label: {
                            HStack(spacing: ToffeeTheme.Spacing.md) {
                                ArtworkView(
                                    artwork: playlist.artwork,
                                    mediaPersistentID: playlist.mediaPersistentID,
                                    title: playlist.name,
                                    size: 48
                                )
                                Text(playlist.name)
                                    .font(ToffeeTypography.trackTitle)
                                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            }
                        }
                        .listRowBackground(ToffeeTheme.Colors.background)
                        .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
    }

    private func shouldShow(_ target: SearchScope) -> Bool {
        viewModel.scope == .all || viewModel.scope == target
    }

    private var emptyAndHistoryView: some View {
        ScrollView {
            VStack(spacing: ToffeeTheme.Spacing.lg) {
                if !preferences.searchHistory.isEmpty {
                    VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                        HStack {
                            Text("Recent Searches")
                                .font(ToffeeTypography.sectionTitle)
                                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            Spacer()
                            Button("Clear") {
                                preferences.clearSearchHistory()
                            }
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        }

                        ForEach(preferences.searchHistory, id: \.self) { term in
                            HStack {
                                Button {
                                    viewModel.updateQuery(term)
                                } label: {
                                    HStack(spacing: ToffeeTheme.Spacing.sm) {
                                        Image(systemName: "clock")
                                            .font(.caption)
                                            .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                                        Text(term)
                                            .font(ToffeeTypography.trackTitle)
                                            .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    preferences.removeSearchQuery(term)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2)
                                        .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 6)
                            Divider().overlay(ToffeeTheme.Colors.hairline)
                        }
                    }
                    .padding(.horizontal, ToffeeTheme.Spacing.md)
                    .padding(.top, ToffeeTheme.Spacing.sm)
                }

                VStack(spacing: ToffeeTheme.Spacing.md) {
                    ToffeeRiveMascotView(
                        snapshot: .empty,
                        context: .emptyState,
                        size: 112,
                        fallbackStyle: .hero(size: 112, includeWordmark: false)
                    )
                    Text("What Shall We Spin?")
                        .font(ToffeeTypography.sectionTitle)
                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    Text("Search your Apple Music songs, albums, artists, and playlists.")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, ToffeeTheme.Spacing.xl)
                .padding(.horizontal, ToffeeTheme.Spacing.xl)
            }
            .padding(.bottom, 100)
        }
    }

    private var noResultsPrompt: some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            Spacer()
            ToffeeRiveMascotView(
                snapshot: .empty,
                context: .emptyState,
                size: 88,
                fallbackStyle: .badge(size: 72)
            )
            Text("No matches for \"\(viewModel.query)\"")
                .font(ToffeeTypography.trackTitle)
                .foregroundStyle(ToffeeTheme.Colors.primaryText)
            Text("Try another song, album, or artist name.")
                .font(ToffeeTypography.caption)
                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

#if DEBUG
#Preview {
    SearchView(
        viewModel: SearchViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        ),
        preferences: UserPreferences(),
        onAddTrackToPlaylist: { _ in }
    )
}
#endif

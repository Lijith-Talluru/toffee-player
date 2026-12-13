import SwiftData
import SwiftUI

struct LibraryView: View {
    @Bindable var viewModel: LibraryViewModel
    @Bindable var playlistsViewModel: PlaylistsViewModel
    let onAddTrackToPlaylist: (TrackItem) -> Void

    @State private var isShowingOfflineManager = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.authorizationState != .authorized {
                    ScrollView {
                        AuthorizationGateView(
                            authorizationState: viewModel.authorizationState,
                            onRequestAuthorization: viewModel.requestAuthorization
                        )
                        .padding(ToffeeTheme.Spacing.md)
                    }
                } else {
                    VStack(spacing: 0) {
                        HStack(spacing: ToffeeTheme.Spacing.sm) {
                            Picker("Section", selection: $viewModel.selectedSection) {
                                ForEach(LibrarySection.allCases) { section in
                                    Text(section.rawValue).tag(section)
                                }
                            }
                            .pickerStyle(.segmented)

                            if viewModel.selectedSection == .albums {
                                Button {
                                    viewModel.albumsLayout = viewModel.albumsLayout == .grid ? .list : .grid
                                } label: {
                                    Image(
                                        systemName: viewModel.albumsLayout == .grid
                                            ? "list.bullet"
                                            : "square.grid.2x2"
                                    )
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                    .frame(width: 34, height: 32)
                                    .background(ToffeeTheme.Colors.elevatedSurface, in: RoundedRectangle(cornerRadius: 8))
                                }
                                .accessibilityLabel("Toggle albums layout")
                            }
                        }
                        .padding(.horizontal, ToffeeTheme.Spacing.md)
                        .padding(.vertical, ToffeeTheme.Spacing.sm)

                        sectionContent
                    }
                }
            }
            .background(ToffeePaperBackground())
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingOfflineManager = true
                    } label: {
                        Label("Add Offline Music", systemImage: "plus.circle")
                    }
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                }
            }
            .sheet(isPresented: $isShowingOfflineManager) {
                OfflineMusicManagerSheet {
                    Task { await viewModel.loadLibrary() }
                }
            }
            .searchable(text: $viewModel.filterText, prompt: "Filter songs, albums, artists")
            .navigationDestination(for: AlbumItem.self) { album in
                AlbumDetailView(
                    album: album,
                    currentTrackID: viewModel.currentTrackID,
                    isPlaying: viewModel.isPlaying,
                    loadTracks: { await viewModel.fetchTracks(for: album) },
                    onPlayTrack: { track, tracks in
                        viewModel.playTrack(track, in: tracks)
                    },
                    onPlayAlbum: {
                        viewModel.playAlbum(album)
                    },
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
                    onPlayTrack: { track, tracks in
                        viewModel.playTrack(track, in: tracks)
                    },
                    onPlayAlbum: { album in
                        viewModel.playAlbum(album)
                    },
                    onAddTrackToPlaylist: onAddTrackToPlaylist,
                    onPlayNext: { viewModel.enqueueNext($0) },
                    onAddToQueue: { viewModel.enqueueLater($0) }
                )
            }
            .task {
                await viewModel.loadLibrary()
            }
        }
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch viewModel.selectedSection {
        case .albums:
            AlbumsGridView(
                albums: viewModel.filteredAlbums,
                layoutMode: viewModel.albumsLayout,
                onPlayAlbum: { viewModel.playAlbum($0) }
            )
        case .artists:
            ArtistsListView(artists: viewModel.filteredArtists)
        case .songs:
            SongsListView(
                tracks: viewModel.filteredSongs,
                currentTrackID: viewModel.currentTrackID,
                isPlaying: viewModel.isPlaying,
                onSelectTrack: { track in
                    viewModel.playTrack(track, in: viewModel.filteredSongs)
                },
                onAddToPlaylist: onAddTrackToPlaylist,
                onPlayNext: { viewModel.enqueueNext($0) },
                onAddToQueue: { viewModel.enqueueLater($0) }
            )
        case .playlists:
            PlaylistsEmbeddedView(viewModel: playlistsViewModel)
        }
    }
}

#if DEBUG
#Preview {
    LibraryView(
        viewModel: LibraryViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        ),
        playlistsViewModel: PlaylistsViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        ),
        onAddTrackToPlaylist: { _ in }
    )
    .modelContainer(try! PersistenceController.makeContainer(inMemory: true))
}
#endif

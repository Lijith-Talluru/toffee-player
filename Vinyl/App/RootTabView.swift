import SwiftUI

/// Root tab container coordinating Home, Search, Library, Settings,
/// the persistent MiniPlayerBar, and the modal NowPlayingView.
struct RootTabView: View {
    @Bindable var appState: AppState
    let dependencies: AppDependencies

    @State private var preferences = UserPreferences()
    @State private var homeViewModel: HomeViewModel
    @State private var libraryViewModel: LibraryViewModel
    @State private var playlistsViewModel: PlaylistsViewModel
    @State private var searchViewModel: SearchViewModel
    @State private var nowPlayingViewModel: NowPlayingViewModel

    @State private var trackPendingPlaylistAddition: TrackItem?

    init(appState: AppState, dependencies: AppDependencies) {
        self.appState = appState
        self.dependencies = dependencies
        _homeViewModel = State(initialValue: HomeViewModel(
            musicService: dependencies.musicService,
            playbackService: dependencies.playbackService,
            authService: dependencies.authService
        ))
        _libraryViewModel = State(initialValue: LibraryViewModel(
            musicService: dependencies.musicService,
            playbackService: dependencies.playbackService,
            authService: dependencies.authService
        ))
        _playlistsViewModel = State(initialValue: PlaylistsViewModel(
            musicService: dependencies.musicService,
            playbackService: dependencies.playbackService,
            authService: dependencies.authService
        ))
        _searchViewModel = State(initialValue: SearchViewModel(
            musicService: dependencies.musicService,
            playbackService: dependencies.playbackService,
            authService: dependencies.authService
        ))
        _nowPlayingViewModel = State(initialValue: NowPlayingViewModel(
            playbackService: dependencies.playbackService
        ))
    }

    var body: some View {
        @Bindable var router = appState.router

        ZStack(alignment: .bottom) {
            TabView(selection: $router.selectedTab) {
                Tab(RootTab.home.title, systemImage: RootTab.home.systemImage, value: .home) {
                    HomeView(
                        viewModel: homeViewModel,
                        preferences: preferences,
                        playlistsViewModel: playlistsViewModel,
                        onOpenNowPlaying: { router.isNowPlayingPresented = true },
                        onOpenLocalPlaylist: { _ in
                            libraryViewModel.selectedSection = .playlists
                            router.selectedTab = .library
                        },
                        onOpenSearchTab: { router.selectedTab = .search },
                        onOpenLibraryTab: {
                            libraryViewModel.selectedSection = .playlists
                            router.selectedTab = .library
                        },
                        onAddTrackToPlaylist: { trackPendingPlaylistAddition = $0 }
                    )
                }

                Tab(RootTab.search.title, systemImage: RootTab.search.systemImage, value: .search) {
                    SearchView(
                        viewModel: searchViewModel,
                        preferences: preferences,
                        onAddTrackToPlaylist: { trackPendingPlaylistAddition = $0 }
                    )
                }

                Tab(RootTab.library.title, systemImage: RootTab.library.systemImage, value: .library) {
                    LibraryView(
                        viewModel: libraryViewModel,
                        playlistsViewModel: playlistsViewModel,
                        onAddTrackToPlaylist: { trackPendingPlaylistAddition = $0 }
                    )
                }

                Tab(RootTab.settings.title, systemImage: RootTab.settings.systemImage, value: .settings) {
                    SettingsView(
                        preferences: preferences,
                        authService: dependencies.authService,
                        musicService: dependencies.musicService
                    )
                }
            }
            .tint(ToffeeTheme.Colors.accent)

            MiniPlayerBar(
                snapshot: dependencies.playbackService.snapshot,
                onTapBar: { router.isNowPlayingPresented = true },
                onTogglePlayPause: nowPlayingViewModel.togglePlayPause,
                onSkipNext: nowPlayingViewModel.skipToNext
            )
            .padding(.bottom, 58)
        }
        .preferredColorScheme(preferences.appearanceMode.preferredColorScheme)
        .fullScreenCover(isPresented: $router.isNowPlayingPresented) {
            NowPlayingView(
                viewModel: nowPlayingViewModel,
                preferences: preferences,
                onAddCurrentTrackToPlaylist: { track in
                    router.isNowPlayingPresented = false
                    trackPendingPlaylistAddition = track
                }
            )
        }
        .sheet(item: $trackPendingPlaylistAddition) { track in
            AddTrackToPlaylistSheet(track: track)
        }
        .alert(
            "Playback Notice",
            isPresented: Binding(
                get: { appState.activeErrorMessage != nil },
                set: { if !$0 { appState.dismissError() } }
            )
        ) {
            Button("OK", role: .cancel) {
                appState.dismissError()
            }
        } message: {
            Text(appState.activeErrorMessage ?? "")
        }
        .onChange(of: homeViewModel.errorMessage) { _, msg in forwardError(msg) { homeViewModel.errorMessage = nil } }
        .onChange(of: libraryViewModel.errorMessage) { _, msg in forwardError(msg) { libraryViewModel.errorMessage = nil } }
        .onChange(of: playlistsViewModel.errorMessage) { _, msg in forwardError(msg) { playlistsViewModel.errorMessage = nil } }
        .onChange(of: searchViewModel.errorMessage) { _, msg in forwardError(msg) { searchViewModel.errorMessage = nil } }
        .onChange(of: nowPlayingViewModel.errorMessage) { _, msg in forwardError(msg) { nowPlayingViewModel.errorMessage = nil } }
        .onAppear {
            dependencies.widgetSyncCoordinator?.liveActivityCoordinator.isEnabled = preferences.liveActivityEnabled
        }
        .onChange(of: preferences.liveActivityEnabled) { _, enabled in
            dependencies.widgetSyncCoordinator?.liveActivityCoordinator.isEnabled = enabled
            if !enabled {
                Task {
                    await dependencies.widgetSyncCoordinator?.liveActivityCoordinator.endAllActivities()
                }
            }
        }
    }

    private func forwardError(_ message: String?, clear: () -> Void) {
        guard let message else { return }
        appState.activeErrorMessage = message
        clear()
    }
}

#if DEBUG
#Preview {
    RootTabView(appState: AppState(), dependencies: .makePreview())
        .modelContainer(try! PersistenceController.makeContainer(inMemory: true))
}
#endif

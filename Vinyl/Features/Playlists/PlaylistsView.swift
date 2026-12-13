import SwiftData
import SwiftUI

/// Playlists section embedded inside `LibraryView` (and reusable standalone).
struct PlaylistsEmbeddedView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LocalPlaylist.updatedAt, order: .reverse) private var localPlaylists: [LocalPlaylist]

    @Bindable var viewModel: PlaylistsViewModel
    @State private var isCreatingPlaylist = false

    var body: some View {
        List {
            Section {
                Button {
                    isCreatingPlaylist = true
                } label: {
                    HStack(spacing: ToffeeTheme.Spacing.md) {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(ToffeeTheme.Colors.accent)
                            .frame(width: 48, height: 48)
                            .background(ToffeeTheme.Colors.elevatedSurface, in: RoundedRectangle(cornerRadius: ToffeeTheme.Radius.sm))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("New Custom Playlist")
                                .font(ToffeeTypography.trackTitle)
                                .foregroundStyle(ToffeeTheme.Colors.primaryText)
                            Text("Custom cover art, track reordering & local persistence")
                                .font(ToffeeTypography.caption)
                                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(ToffeeTheme.Colors.background)
                .listRowSeparatorTint(ToffeeTheme.Colors.hairline)

                ForEach(localPlaylists) { playlist in
                    NavigationLink(value: playlist.id) {
                        LocalPlaylistRow(playlist: playlist)
                    }
                    .listRowBackground(ToffeeTheme.Colors.background)
                    .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                }
                .onDelete { offsets in
                    for index in offsets {
                        viewModel.deletePlaylist(localPlaylists[index], in: modelContext)
                    }
                }
            } header: {
                Text("Custom Playlists")
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            }

            if !viewModel.libraryPlaylists.isEmpty {
                Section {
                    ForEach(viewModel.libraryPlaylists) { playlist in
                        NavigationLink(value: playlist) {
                            ApplePlaylistRow(playlist: playlist)
                        }
                        .listRowBackground(ToffeeTheme.Colors.background)
                        .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                    }
                } header: {
                    Text("Apple Music Library")
                        .font(ToffeeTypography.caption)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(ToffeePaperBackground())
        .sheet(isPresented: $isCreatingPlaylist) {
            PlaylistEditorSheet(
                mode: .create,
                onSave: { name, summary, artworkData in
                    viewModel.createPlaylist(
                        name: name,
                        summary: summary,
                        artworkData: artworkData,
                        in: modelContext
                    )
                }
            )
        }
        .navigationDestination(for: UUID.self) { playlistID in
            if let playlist = localPlaylists.first(where: { $0.id == playlistID }) {
                LocalPlaylistDetailView(playlist: playlist, viewModel: viewModel)
            }
        }
        .navigationDestination(for: PlaylistItem.self) { playlist in
            ApplePlaylistDetailView(playlist: playlist, viewModel: viewModel)
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
        .task {
            await viewModel.loadAppleMusicPlaylists()
        }
    }
}

struct PlaylistsView: View {
    @Bindable var viewModel: PlaylistsViewModel

    var body: some View {
        NavigationStack {
            PlaylistsEmbeddedView(viewModel: viewModel)
                .navigationTitle("Playlists")
        }
    }
}

private struct LocalPlaylistRow: View {
    let playlist: LocalPlaylist

    var body: some View {
        HStack(spacing: ToffeeTheme.Spacing.md) {
            ArtworkView(
                artwork: nil,
                imageData: playlist.customArtworkData,
                title: playlist.name,
                size: 52,
                cornerRadius: ToffeeTheme.Radius.sm
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(playlist.name)
                    .font(ToffeeTypography.trackTitle)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                Text("\(playlist.tracks.count) tracks")
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ApplePlaylistRow: View {
    let playlist: PlaylistItem

    var body: some View {
        HStack(spacing: ToffeeTheme.Spacing.md) {
            ArtworkView(
                artwork: playlist.artwork,
                mediaPersistentID: playlist.mediaPersistentID,
                title: playlist.name,
                size: 52,
                cornerRadius: ToffeeTheme.Radius.sm
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(playlist.name)
                    .font(ToffeeTypography.trackTitle)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                Text("Apple Music")
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
            }
        }
        .padding(.vertical, 4)
    }
}

#if DEBUG
#Preview {
    PlaylistsView(
        viewModel: PlaylistsViewModel(
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService(),
            authService: PreviewAuthorizationService()
        )
    )
    .modelContainer(try! PersistenceController.makeContainer(inMemory: true))
}
#endif

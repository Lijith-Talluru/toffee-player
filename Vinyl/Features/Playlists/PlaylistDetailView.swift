import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LocalPlaylistDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let playlist: LocalPlaylist
    @Bindable var viewModel: PlaylistsViewModel

    @State private var editMode: EditMode = .inactive
    @State private var isEditingDetails = false
    @State private var isConfirmingDelete = false
    @State private var isShowingOfflineManager = false
    @State private var pendingTrackLinking: (trackID: String, index: Int)? = nil
    @State private var entryToShift: LocalPlaylistTrack? = nil
    @State private var infoBanner: String? = nil

    @Query(sort: \LocalPlaylist.updatedAt, order: .reverse) private var allPlaylists: [LocalPlaylist]

    var body: some View {
        let orderedTracks = playlist.sortedTracks

        List {
            headerSection(trackCount: orderedTracks.count)
                .listRowBackground(ToffeeTheme.Colors.background)
                .listRowSeparator(.hidden)

            if let infoBanner {
                Text(infoBanner)
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                    .listRowBackground(ToffeeTheme.Colors.cardSurface)
            }

            if orderedTracks.isEmpty {
                Text("No songs added yet. Tap '+' on any track in Library or use the top-right menu to add available songs.")
                    .font(ToffeeTypography.artistSubtitle)
                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    .listRowBackground(ToffeeTheme.Colors.background)
            } else {
                ForEach(Array(orderedTracks.enumerated()), id: \.element.id) { index, entry in
                    let track = entry.toTrackItem()
                    TrackRowView(
                        track: track,
                        isCurrentTrack: track.id == viewModel.currentTrackID,
                        isPlaying: viewModel.isPlaying,
                        onTap: {
                            if track.isPlayable {
                                viewModel.playLocalPlaylist(playlist, startingAt: index)
                            } else {
                                pendingTrackLinking = (track.id, index)
                            }
                        },
                        onMoveToPlaylist: {
                            entryToShift = entry
                        },
                        onPlayNext: { viewModel.enqueueNext(track) },
                        onAddToQueue: { viewModel.enqueueLater(track) }
                    )
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button {
                            entryToShift = entry
                        } label: {
                            Label("Shift", systemImage: "arrow.right.arrow.left")
                        }
                        .tint(ToffeeTheme.Colors.accent)
                    }
                    .listRowBackground(ToffeeTheme.Colors.background)
                    .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                }
                .onDelete { offsets in
                    viewModel.removeTracks(at: offsets, from: playlist, in: modelContext)
                }
                .onMove { source, destination in
                    viewModel.moveTracks(from: source, to: destination, in: playlist, context: modelContext)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(ToffeePaperBackground())
        .environment(\.editMode, $editMode)
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task {
                            let added = await viewModel.addAllAvailableSongs(to: playlist, in: modelContext)
                            infoBanner = added > 0
                                ? "Added \(added) available song\(added == 1 ? "" : "s") to \(playlist.name)."
                                : "All available library songs are already in \(playlist.name)."
                        }
                    } label: {
                        Label("Add All Available Songs", systemImage: "music.note.list")
                    }

                    Button {
                        isShowingOfflineManager = true
                    } label: {
                        Label("Import Offline Audio", systemImage: "arrow.down.circle")
                    }

                    Button {
                        editMode = editMode.isEditing ? .inactive : .active
                    } label: {
                        Label(
                            editMode.isEditing ? "Done Reordering" : "Reorder & Remove Tracks",
                            systemImage: "arrow.up.arrow.down"
                        )
                    }

                    Button {
                        isEditingDetails = true
                    } label: {
                        Label("Edit Details & Cover Art", systemImage: "pencil")
                    }

                    Button(role: .destructive) {
                        isConfirmingDelete = true
                    } label: {
                        Label("Delete Playlist", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                }
            }
        }
        .sheet(isPresented: $isEditingDetails) {
            PlaylistEditorSheet(
                mode: .edit(
                    currentName: playlist.name,
                    currentSummary: playlist.summary,
                    currentArtworkData: playlist.customArtworkData
                ),
                onSave: { newName, newSummary, newArtworkData in
                    viewModel.updatePlaylist(
                        playlist,
                        name: newName,
                        summary: newSummary,
                        artworkData: newArtworkData,
                        in: modelContext
                    )
                }
            )
        }
        .sheet(isPresented: $isShowingOfflineManager) {
            OfflineMusicManagerSheet()
        }
        .sheet(item: $entryToShift) { entry in
            ShiftTrackToPlaylistSheet(
                trackTitle: entry.title,
                sourcePlaylist: playlist,
                otherPlaylists: allPlaylists.filter { $0.id != playlist.id },
                onSelectDestination: { target in
                    viewModel.moveTrack(entry, from: playlist, to: target, in: modelContext)
                    infoBanner = "Moved \"\(entry.title)\" to \(target.name)."
                },
                onCreateNewAndMove: { newName in
                    let newPlaylist = LocalPlaylist(name: newName)
                    modelContext.insert(newPlaylist)
                    viewModel.moveTrack(entry, from: playlist, to: newPlaylist, in: modelContext)
                    infoBanner = "Moved \"\(entry.title)\" to \(newPlaylist.name)."
                }
            )
        }
        .fileImporter(
            isPresented: Binding(
                get: { pendingTrackLinking != nil },
                set: { if !$0 { pendingTrackLinking = nil } }
            ),
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            guard let target = pendingTrackLinking else { return }
            pendingTrackLinking = nil
            if case .success(let urls) = result, let firstURL = urls.first {
                Task {
                    do {
                        _ = try await OfflineMusicLibrary.shared.linkAudioFile(
                            from: firstURL,
                            toTrackKey: target.trackID,
                            in: modelContext
                        )
                        viewModel.playLocalPlaylist(playlist, startingAt: target.index)
                    } catch {
                        viewModel.errorMessage = error.localizedDescription
                    }
                }
            }
        }
        .confirmationDialog(
            "Delete \"\(playlist.name)\"?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Playlist", role: .destructive) {
                viewModel.deletePlaylist(playlist, in: modelContext)
                dismiss()
            }
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
    }

    private func headerSection(trackCount: Int) -> some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            ArtworkView(
                artwork: nil,
                imageData: playlist.customArtworkData,
                title: playlist.name,
                size: 196,
                cornerRadius: ToffeeTheme.Radius.lg
            )

            VStack(spacing: 4) {
                Text(playlist.name)
                    .font(ToffeeTypography.trackTitleLarge)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                if let summary = playlist.summary, !summary.isEmpty {
                    Text(summary)
                        .font(ToffeeTypography.artistSubtitle)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                }
                Text("\(trackCount) tracks")
                    .font(ToffeeTypography.caption)
                    .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
            }

            Button {
                viewModel.playLocalPlaylist(playlist, startingAt: 0)
            } label: {
                Label("Play Playlist", systemImage: "play.fill")
                    .font(ToffeeTypography.trackTitle)
                    .foregroundStyle(ToffeeTheme.Colors.accentContrast)
                    .padding(.horizontal, ToffeeTheme.Spacing.xl)
                    .padding(.vertical, 11)
                    .background(
                        trackCount > 0 ? ToffeeTheme.Colors.accent : ToffeeTheme.Colors.elevatedSurface,
                        in: Capsule()
                    )
            }
            .disabled(trackCount == 0)
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, ToffeeTheme.Spacing.md)
    }
}

struct ApplePlaylistDetailView: View {
    let playlist: PlaylistItem
    @Bindable var viewModel: PlaylistsViewModel

    @State private var tracks: [TrackItem] = []

    var body: some View {
        List {
            VStack(spacing: ToffeeTheme.Spacing.md) {
                ArtworkView(
                    artwork: playlist.artwork,
                    mediaPersistentID: playlist.mediaPersistentID,
                    title: playlist.name,
                    size: 196,
                    cornerRadius: ToffeeTheme.Radius.lg
                )
                Text(playlist.name)
                    .font(ToffeeTypography.trackTitleLarge)
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                if let desc = playlist.descriptionText, !desc.isEmpty {
                    Text(desc)
                        .font(ToffeeTypography.artistSubtitle)
                        .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                        .multilineTextAlignment(.center)
                }
                Button {
                    viewModel.playAppleMusicPlaylist(playlist, startingAt: 0)
                } label: {
                    Label("Play Playlist", systemImage: "play.fill")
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
            .listRowBackground(ToffeeTheme.Colors.background)
            .listRowSeparator(.hidden)

            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                TrackRowView(
                    track: track,
                    isCurrentTrack: track.id == viewModel.currentTrackID,
                    isPlaying: viewModel.isPlaying,
                    onTap: {
                        viewModel.playAppleMusicPlaylist(playlist, startingAt: index)
                    },
                    onPlayNext: { viewModel.enqueueNext(track) },
                    onAddToQueue: { viewModel.enqueueLater(track) }
                )
                .listRowBackground(ToffeeTheme.Colors.background)
                .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(ToffeePaperBackground())
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
        .task {
            tracks = await viewModel.fetchTracks(for: playlist)
        }
    }
}

private struct ShiftTrackToPlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss

    let trackTitle: String
    let sourcePlaylist: LocalPlaylist
    let otherPlaylists: [LocalPlaylist]
    let onSelectDestination: (LocalPlaylist) -> Void
    let onCreateNewAndMove: (String) -> Void

    @State private var newPlaylistName: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if otherPlaylists.isEmpty {
                        Text("No other playlists yet. Create one below to shift this song into it.")
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    } else {
                        ForEach(otherPlaylists) { target in
                            Button {
                                onSelectDestination(target)
                                dismiss()
                            } label: {
                                HStack(spacing: ToffeeTheme.Spacing.md) {
                                    ArtworkView(
                                        artwork: nil,
                                        imageData: target.customArtworkData,
                                        title: target.name,
                                        size: 40,
                                        cornerRadius: ToffeeTheme.Radius.sm
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(target.name)
                                            .font(ToffeeTypography.trackTitle)
                                            .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                        Text("\(target.tracks.count) tracks")
                                            .font(ToffeeTypography.caption)
                                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(ToffeeTheme.Colors.accent)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    Text("Move \"\(trackTitle)\" from \(sourcePlaylist.name) to:")
                }

                Section("Or Create New Playlist") {
                    TextField("New Playlist Name", text: $newPlaylistName)
                    Button("Create & Move Song") {
                        let trimmed = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onCreateNewAndMove(trimmed)
                        dismiss()
                    }
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                    .disabled(newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ToffeePaperBackground())
            .navigationTitle("Shift Song")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

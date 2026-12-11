import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct PlaylistEditorSheet: View {
    enum Mode {
        case create
        case edit(currentName: String, currentSummary: String?, currentArtworkData: Data?)

        var navigationTitle: String {
            switch self {
            case .create: return "New Playlist"
            case .edit: return "Edit Playlist"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    let mode: Mode
    let onSave: (String, String?, Data?) -> Void

    @State private var name: String = ""
    @State private var summary: String = ""
    @State private var artworkData: Data?
    @State private var selectedPhotoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("Cover Artwork") {
                    HStack(spacing: ToffeeTheme.Spacing.md) {
                        ArtworkView(
                            artwork: nil,
                            imageData: artworkData,
                            title: name.isEmpty ? "Playlist" : name,
                            size: 84,
                            cornerRadius: ToffeeTheme.Radius.md
                        )

                        VStack(alignment: .leading, spacing: ToffeeTheme.Spacing.sm) {
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Text(artworkData == nil ? "Choose Cover Image" : "Change Cover Image")
                                    .font(ToffeeTypography.trackTitle)
                                    .foregroundStyle(ToffeeTheme.Colors.accent)
                            }
                            if artworkData != nil {
                                Button("Remove Custom Cover", role: .destructive) {
                                    artworkData = nil
                                    selectedPhotoItem = nil
                                }
                                .font(ToffeeTypography.caption)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Details") {
                    TextField("Playlist Name", text: $name)
                    TextField("Description (optional)", text: $summary, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ToffeeTheme.Colors.background)
            .navigationTitle(mode.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name, summary.isEmpty ? nil : summary, artworkData)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if case .edit(let currentName, let currentSummary, let currentArtworkData) = mode {
                    name = currentName
                    summary = currentSummary ?? ""
                    artworkData = currentArtworkData
                }
            }
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let raw = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: raw),
                       let compressed = ImageDownsampler.jpegData(from: image, maxDimension: 600, quality: 0.85) {
                        artworkData = compressed
                    }
                }
            }
        }
    }
}

/// Reusable sheet triggered from any track row or Now Playing to add a song to a custom playlist.
struct AddTrackToPlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LocalPlaylist.updatedAt, order: .reverse) private var localPlaylists: [LocalPlaylist]

    let track: TrackItem
    @State private var newPlaylistName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Quick Create") {
                    HStack {
                        TextField("New playlist name", text: $newPlaylistName)
                        Button("Add") {
                            createAndAppend()
                        }
                        .disabled(newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("Your Custom Playlists") {
                    if localPlaylists.isEmpty {
                        Text("Create a playlist above to save \"\(track.title)\".")
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                    } else {
                        ForEach(localPlaylists) { playlist in
                            let alreadyAdded = playlist.tracks.contains { $0.musicItemID == track.id }
                            Button {
                                if !alreadyAdded {
                                    append(track, to: playlist)
                                }
                                dismiss()
                            } label: {
                                HStack {
                                    Text(playlist.name)
                                        .foregroundStyle(ToffeeTheme.Colors.primaryText)
                                    Spacer()
                                    if alreadyAdded {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(ToffeeTheme.Colors.accent)
                                    } else {
                                        Text("\(playlist.tracks.count)")
                                            .font(ToffeeTypography.caption)
                                            .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add to Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func createAndAppend() {
        let trimmed = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let playlist = LocalPlaylist(name: trimmed)
        modelContext.insert(playlist)
        append(track, to: playlist)
        dismiss()
    }

    private func append(_ track: TrackItem, to playlist: LocalPlaylist) {
        let nextOrder = (playlist.tracks.map(\.sortOrder).max() ?? -1) + 1
        let item = LocalPlaylistTrack(
            musicItemID: track.id,
            title: track.title,
            artistName: track.artistName,
            albumTitle: track.albumTitle,
            duration: track.duration,
            sortOrder: nextOrder,
            playlist: playlist
        )
        playlist.tracks.append(item)
        playlist.updatedAt = .now
        try? modelContext.save()
    }
}

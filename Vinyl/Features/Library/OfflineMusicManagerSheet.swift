import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Unified sheet for importing local audio files/folders, downloading direct DRM-free audio links,
/// and generating starter playlists from a typed list of favorite songs.
struct OfflineMusicManagerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OfflineTrack.addedAt, order: .reverse) private var offlineTracks: [OfflineTrack]

    var onLibraryChanged: (() -> Void)? = nil

    @State private var isShowingFileImporter = false
    @State private var isWorking = false
    @State private var statusBanner: String?
    @State private var errorBanner: String?

    @State private var downloadURLText: String = ""
    @State private var downloadCustomTitle: String = ""
    @State private var downloadCustomArtist: String = ""

    @State private var starterPlaylistName: String = "Heavy Rotation"
    @State private var starterTrackListText: String = ""

    private var playableOfflineTracks: [OfflineTrack] {
        offlineTracks.filter(\.isAudioAvailable)
    }

    private var pendingWishlistTracks: [OfflineTrack] {
        offlineTracks.filter { !$0.isAudioAvailable }
    }

    var body: some View {
        NavigationStack {
            List {
                if let statusBanner {
                    Section {
                        Label(statusBanner, systemImage: "checkmark.circle.fill")
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(ToffeeTheme.Colors.accent)
                    }
                    .listRowBackground(ToffeeTheme.Colors.cardSurface)
                }

                if let errorBanner {
                    Section {
                        Label(errorBanner, systemImage: "exclamationmark.triangle.fill")
                            .font(ToffeeTypography.caption)
                            .foregroundStyle(.red)
                    }
                    .listRowBackground(ToffeeTheme.Colors.cardSurface)
                }

                Section {
                    Button {
                        isShowingFileImporter = true
                    } label: {
                        HStack {
                            Label("Import Audio Files or Folder", systemImage: "folder.badge.plus")
                                .font(ToffeeTypography.trackTitle)
                            Spacer()
                            if isWorking {
                                ProgressView()
                            }
                        }
                    }
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                    .disabled(isWorking)

                    Button {
                        Task { await scanFilesFolder() }
                    } label: {
                        Label("Scan Toffee Player Folder", systemImage: "arrow.clockwise")
                            .font(ToffeeTypography.trackTitle)
                    }
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    .disabled(isWorking)

                    Button {
                        Task { await refreshMissingArtwork() }
                    } label: {
                        Label("Fetch Movie & Album Cover Art", systemImage: "photo.on.rectangle.angled")
                            .font(ToffeeTypography.trackTitle)
                    }
                    .foregroundStyle(ToffeeTheme.Colors.primaryText)
                    .disabled(isWorking)
                } header: {
                    Text("Local Audio Files")
                } footer: {
                    Text("Supports MP3, M4A, AAC, FLAC, ALAC, and WAV. You can also drop music directly into Files → On My iPhone → Toffee Player.")
                }

                Section {
                    TextField("https://.../track.mp3", text: $downloadURLText)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    TextField("Track Title (optional)", text: $downloadCustomTitle)
                    TextField("Artist Name (optional)", text: $downloadCustomArtist)

                    Button {
                        Task { await performDirectDownload() }
                    } label: {
                        Label("Download Direct Audio Link", systemImage: "arrow.down.circle.fill")
                            .font(ToffeeTypography.trackTitle)
                    }
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                    .disabled(isWorking || downloadURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text("Direct Audio Download")
                } footer: {
                    Text("Works with direct DRM-free .mp3, .m4a, .flac, or .wav file links (for example from your personal drive or netlabels).")
                }

                Section {
                    TextField("Playlist Name", text: $starterPlaylistName)

                    ZStack(alignment: .topLeading) {
                        if starterTrackListText.isEmpty {
                            Text("Paste favorite songs (one per line):\nArtist - Song Title\nAnother Track")
                                .font(ToffeeTypography.caption)
                                .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $starterTrackListText)
                            .font(ToffeeTypography.artistSubtitle)
                            .frame(minHeight: 96)
                            .scrollContentBackground(.hidden)
                    }

                    Button {
                        createStarterPlaylist()
                    } label: {
                        Label("Create Starter Playlist", systemImage: "text.badge.plus")
                            .font(ToffeeTypography.trackTitle)
                    }
                    .foregroundStyle(ToffeeTheme.Colors.accent)
                    .disabled(isWorking || starterTrackListText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text("Starter Mix From Song List")
                } footer: {
                    Text("Creates a custom playlist from your list. Matching local audio files play immediately, and newly imported files auto-link by song name.")
                }

                if !playableOfflineTracks.isEmpty {
                    Section("Offline Audio (\(playableOfflineTracks.count))") {
                        ForEach(playableOfflineTracks) { track in
                            HStack(spacing: ToffeeTheme.Spacing.md) {
                                ArtworkView(
                                    artwork: nil,
                                    localArtworkFileName: track.artworkFileName,
                                    title: track.title,
                                    size: 42,
                                    cornerRadius: ToffeeTheme.Radius.sm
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
                                Spacer()
                                if track.duration > 0 {
                                    Text(TimeFormatting.formatDuration(track.duration))
                                        .font(ToffeeTypography.monoTime)
                                        .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                                }
                            }
                        }
                        .onDelete { offsets in
                            deleteTracks(offsets, from: playableOfflineTracks)
                        }
                    }
                }

                if !pendingWishlistTracks.isEmpty {
                    Section("Waiting For Audio File (\(pendingWishlistTracks.count))") {
                        ForEach(pendingWishlistTracks) { track in
                            HStack {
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
                                Spacer()
                                Text("No file")
                                    .font(ToffeeTypography.microLabel)
                                    .foregroundStyle(ToffeeTheme.Colors.tertiaryText)
                            }
                        }
                        .onDelete { offsets in
                            deleteTracks(offsets, from: pendingWishlistTracks)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ToffeePaperBackground())
            .navigationTitle("Offline Music")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onLibraryChanged?()
                        dismiss()
                    }
                }
            }
            .fileImporter(
                isPresented: $isShowingFileImporter,
                allowedContentTypes: [.audio, .folder],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    Task { await importFiles(urls) }
                case .failure(let error):
                    errorBanner = error.localizedDescription
                    statusBanner = nil
                }
            }
        }
    }

    private func importFiles(_ urls: [URL]) async {
        isWorking = true
        errorBanner = nil
        statusBanner = nil
        defer { isWorking = false }

        do {
            let added = try await OfflineMusicLibrary.shared.importPickedURLs(urls, in: modelContext)
            statusBanner = "Imported \(added.count) offline track\(added.count == 1 ? "" : "s")."
            onLibraryChanged?()
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    private func scanFilesFolder() async {
        isWorking = true
        errorBanner = nil
        statusBanner = nil
        defer { isWorking = false }

        let found = await OfflineMusicLibrary.shared.scanDocumentsFolder(in: modelContext)
        if found.isEmpty {
            statusBanner = "No new audio files found in Toffee Player folder."
        } else {
            statusBanner = "Added \(found.count) new track\(found.count == 1 ? "" : "s") from Files."
            onLibraryChanged?()
        }
    }

    private func refreshMissingArtwork() async {
        isWorking = true
        errorBanner = nil
        statusBanner = nil
        defer { isWorking = false }

        let fetched = await OfflineMusicLibrary.shared.fetchMissingCoverArtworkIfNeeded(
            in: modelContext,
            forceRetry: true
        )
        if fetched > 0 {
            statusBanner = "Fetched cover art for \(fetched) song\(fetched == 1 ? "" : "s")."
            onLibraryChanged?()
        } else {
            statusBanner = "All available cover art is already downloaded."
        }
    }

    private func performDirectDownload() async {
        isWorking = true
        errorBanner = nil
        statusBanner = nil
        defer { isWorking = false }

        do {
            let track = try await OfflineMusicLibrary.shared.downloadAudio(
                from: downloadURLText,
                customTitle: downloadCustomTitle,
                customArtist: downloadCustomArtist,
                in: modelContext
            )
            downloadURLText = ""
            downloadCustomTitle = ""
            downloadCustomArtist = ""
            statusBanner = "Downloaded \"\(track.title)\" for offline playback."
            onLibraryChanged?()
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    private func createStarterPlaylist() {
        errorBanner = nil
        statusBanner = nil
        do {
            let summary = try OfflineMusicLibrary.shared.createStarterPlaylist(
                named: starterPlaylistName,
                from: starterTrackListText,
                in: modelContext
            )
            starterTrackListText = ""
            statusBanner = "Created \"\(summary.playlist.name)\" (\(summary.totalEntries) tracks, \(summary.linkedPlayableCount) playable offline)."
            onLibraryChanged?()
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    private func deleteTracks(_ offsets: IndexSet, from list: [OfflineTrack]) {
        for index in offsets {
            OfflineMusicLibrary.shared.deleteOfflineTrack(list[index], in: modelContext)
        }
        onLibraryChanged?()
    }
}

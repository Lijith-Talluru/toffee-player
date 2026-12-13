import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class PlaylistsViewModel {
    private let musicService: any MusicServicing
    private let playbackService: any PlaybackServicing
    private let authService: any AuthorizationServicing

    var libraryPlaylists: [PlaylistItem] = []
    var isLoading = false
    var errorMessage: String?

    init(
        musicService: any MusicServicing,
        playbackService: any PlaybackServicing,
        authService: any AuthorizationServicing
    ) {
        self.musicService = musicService
        self.playbackService = playbackService
        self.authService = authService
    }

    var currentTrackID: String? {
        playbackService.snapshot.currentTrack?.id
    }

    var isPlaying: Bool {
        playbackService.snapshot.isPlaying
    }

    func loadAppleMusicPlaylists() async {
        await authService.refreshStatus()
        guard authService.authorizationState == .authorized else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            libraryPlaylists = try await musicService.fetchLibraryPlaylists(limit: 100)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createPlaylist(
        name: String,
        summary: String?,
        artworkData: Data? = nil,
        in context: ModelContext
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let playlist = LocalPlaylist(
            name: trimmed,
            summary: summary?.trimmingCharacters(in: .whitespacesAndNewlines),
            customArtworkData: artworkData
        )
        context.insert(playlist)
        try? context.save()
    }

    func updatePlaylist(
        _ playlist: LocalPlaylist,
        name: String,
        summary: String?,
        artworkData: Data?,
        in context: ModelContext
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        playlist.name = trimmed
        playlist.summary = summary?.trimmingCharacters(in: .whitespacesAndNewlines)
        playlist.customArtworkData = artworkData
        playlist.updatedAt = .now
        try? context.save()
    }

    func renamePlaylist(_ playlist: LocalPlaylist, to newName: String, summary: String?, in context: ModelContext) {
        updatePlaylist(
            playlist,
            name: newName,
            summary: summary,
            artworkData: playlist.customArtworkData,
            in: context
        )
    }

    func deletePlaylist(_ playlist: LocalPlaylist, in context: ModelContext) {
        context.delete(playlist)
        try? context.save()
    }

    func addTrack(_ track: TrackItem, to playlist: LocalPlaylist, in context: ModelContext) {
        let nextOrder = (playlist.tracks.map(\.sortOrder).max() ?? -1) + 1
        let entry = LocalPlaylistTrack(
            musicItemID: track.id,
            title: track.title,
            artistName: track.artistName,
            albumTitle: track.albumTitle,
            duration: track.duration,
            localAudioFileName: track.localAudioFileName,
            localArtworkFileName: track.localArtworkFileName,
            sortOrder: nextOrder,
            playlist: playlist
        )
        playlist.tracks.append(entry)
        playlist.updatedAt = .now
        try? context.save()
    }

    func removeTracks(at offsets: IndexSet, from playlist: LocalPlaylist, in context: ModelContext) {
        var ordered = playlist.sortedTracks
        for index in offsets {
            let item = ordered[index]
            playlist.tracks.removeAll { $0.id == item.id }
            context.delete(item)
        }
        ordered.remove(atOffsets: offsets)
        normalizeSortOrder(for: ordered)
        playlist.updatedAt = .now
        try? context.save()
    }

    func moveTracks(from source: IndexSet, to destination: Int, in playlist: LocalPlaylist, context: ModelContext) {
        var ordered = playlist.sortedTracks
        ordered.move(fromOffsets: source, toOffset: destination)
        normalizeSortOrder(for: ordered)
        playlist.updatedAt = .now
        try? context.save()
    }

    /// Shifts a single track from `sourcePlaylist` into `destinationPlaylist` without duplicating it.
    func moveTrack(
        _ entry: LocalPlaylistTrack,
        from sourcePlaylist: LocalPlaylist,
        to destinationPlaylist: LocalPlaylist,
        in context: ModelContext
    ) {
        guard sourcePlaylist.id != destinationPlaylist.id else { return }

        let alreadyInDestination = destinationPlaylist.tracks.contains { $0.musicItemID == entry.musicItemID }
        if !alreadyInDestination {
            let nextOrder = (destinationPlaylist.tracks.map(\.sortOrder).max() ?? -1) + 1
            let copied = LocalPlaylistTrack(
                musicItemID: entry.musicItemID,
                title: entry.title,
                artistName: entry.artistName,
                albumTitle: entry.albumTitle,
                duration: entry.duration,
                artworkURLString: entry.artworkURLString,
                localAudioFileName: entry.localAudioFileName,
                localArtworkFileName: entry.localArtworkFileName,
                sortOrder: nextOrder,
                playlist: destinationPlaylist
            )
            destinationPlaylist.tracks.append(copied)
            destinationPlaylist.updatedAt = .now
        }

        sourcePlaylist.tracks.removeAll { $0.id == entry.id }
        context.delete(entry)
        normalizeSortOrder(for: sourcePlaylist.sortedTracks)
        sourcePlaylist.updatedAt = .now
        try? context.save()
    }

    func addAllAvailableSongs(to playlist: LocalPlaylist, in context: ModelContext) async -> Int {
        let librarySongs = (try? await musicService.fetchLibrarySongs(limit: 500)) ?? []
        return OfflineMusicLibrary.shared.addAllAvailableSongs(
            to: playlist,
            additionalTracks: librarySongs,
            in: context
        )
    }

    func playLocalPlaylist(_ playlist: LocalPlaylist, startingAt index: Int = 0) {
        let tracks = playlist.sortedTracks.map { $0.toTrackItem() }
        guard !tracks.isEmpty else { return }
        Task {
            do {
                try await playbackService.play(tracks: tracks, startingAt: index)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func playAppleMusicPlaylist(_ playlist: PlaylistItem, startingAt index: Int = 0) {
        Task {
            do {
                try await playbackService.play(playlist: playlist, startingAt: index)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func enqueueNext(_ track: TrackItem) {
        Task {
            do {
                try await playbackService.enqueueNext(track)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func enqueueLater(_ track: TrackItem) {
        Task {
            do {
                try await playbackService.enqueueLater(track)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func fetchTracks(for playlist: PlaylistItem) async -> [TrackItem] {
        do {
            return try await musicService.fetchTracks(for: playlist)
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    private func normalizeSortOrder(for orderedTracks: [LocalPlaylistTrack]) {
        for (index, track) in orderedTracks.enumerated() {
            track.sortOrder = index
        }
    }
}

import Combine
import Foundation
import MusicKit
import Observation
import OSLog
@preconcurrency import SwiftData

/// Live playback engine backed by `ApplicationMusicPlayer.shared`.
/// Keeps an isolated in-app queue, observes player state & queue transitions,
/// and throttles `playbackTime` updates only while actively playing.
@MainActor
@Observable
final class MusicPlaybackService: PlaybackServicing, PlaybackIntentHandling {
    private let player = ApplicationMusicPlayer.shared
    private let audioSessionCoordinator: AudioSessionCoordinator
    private let logger = Logger(subsystem: "com.personal.vinyl.player", category: "Playback")

    var snapshot: PlaybackStateSnapshot = .empty

    /// Optional callback invoked in Phase 7 to sync App Group widget snapshots.
    var onSnapshotDidChange: ((PlaybackStateSnapshot) -> Void)?

    private var cancellables = Set<AnyCancellable>()
    private var timeUpdateTask: Task<Void, Never>?
    private var shouldResumeAfterInterruption = false

    init(audioSessionCoordinator: AudioSessionCoordinator? = nil) {
        self.audioSessionCoordinator = audioSessionCoordinator ?? AudioSessionCoordinator()
        observePlayer()
        observeAudioSessionEvents()
        syncFromPlayer(notifyExternalObservers: false)
    }

    // MARK: - PlaybackServicing

    func play(track: TrackItem, in queue: [TrackItem]) async throws {
        let items = queue.isEmpty ? [track] : queue
        let startIndex = items.firstIndex(where: { $0.id == track.id }) ?? 0
        try await play(tracks: items, startingAt: startIndex)
    }

    func play(tracks: [TrackItem], startingAt index: Int) async throws {
        try ensureCanPlay()
        guard !tracks.isEmpty else { throw MusicServiceError.itemUnavailable }

        let resolvedSongs = try await resolveSongs(from: tracks)
        guard !resolvedSongs.isEmpty else {
            throw MusicServiceError.itemUnavailable
        }

        let targetID = tracks.indices.contains(index) ? tracks[index].id : tracks[0].id
        let startingSong = resolvedSongs.first(where: { $0.id.rawValue == targetID }) ?? resolvedSongs[0]

        try audioSessionCoordinator.configurePlaybackSession()
        player.queue = ApplicationMusicPlayer.Queue(for: resolvedSongs, startingAt: startingSong)
        try await playQueuePrepared()
    }

    func play(album: AlbumItem, startingAt trackIndex: Int) async throws {
        try ensureCanPlay()
        guard let mkAlbum = album.album else { throw MusicServiceError.itemUnavailable }

        let detailed = try await mkAlbum.with([.tracks])
        let tracks = detailed.tracks?.map(TrackItem.init(track:)) ?? []
        if tracks.isEmpty {
            try audioSessionCoordinator.configurePlaybackSession()
            player.queue = [mkAlbum]
            try await playQueuePrepared()
        } else {
            try await play(tracks: tracks, startingAt: trackIndex)
        }
    }

    func play(playlist: PlaylistItem, startingAt trackIndex: Int) async throws {
        try ensureCanPlay()
        guard let mkPlaylist = playlist.playlist else { throw MusicServiceError.itemUnavailable }

        let detailed = try await mkPlaylist.with([.tracks])
        let tracks = detailed.tracks?.map(TrackItem.init(track:)) ?? []
        if tracks.isEmpty {
            try audioSessionCoordinator.configurePlaybackSession()
            player.queue = [mkPlaylist]
            try await playQueuePrepared()
        } else {
            try await play(tracks: tracks, startingAt: trackIndex)
        }
    }

    func togglePlayPause() async throws {
        if player.state.playbackStatus == .playing {
            pause()
        } else {
            try ensureCanPlay()
            try audioSessionCoordinator.configurePlaybackSession()
            try await playQueuePrepared()
        }
    }

    func pause() {
        player.pause()
        syncFromPlayer()
    }

    func skipToNext() async throws {
        try await player.skipToNextEntry()
        syncFromPlayer()
    }

    func skipToPrevious() async throws {
        if player.playbackTime > 3.0 {
            player.playbackTime = 0
            syncFromPlayer()
        } else {
            try await player.skipToPreviousEntry()
            syncFromPlayer()
        }
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, snapshot.duration))
        player.playbackTime = clamped
        snapshot.elapsedTime = clamped
        onSnapshotDidChange?(snapshot)
    }

    func toggleShuffle() {
        let current = player.state.shuffleMode ?? .off
        player.state.shuffleMode = (current == .off) ? .songs : .off
        syncFromPlayer()
    }

    func cycleRepeatMode() {
        switch player.state.repeatMode {
        case .none, nil:
            player.state.repeatMode = .all
        case .all:
            player.state.repeatMode = .one
        case .one:
            player.state.repeatMode = .none
        @unknown default:
            player.state.repeatMode = .none
        }
        syncFromPlayer()
    }

    func refreshFromSystemState(forceWidgetSync: Bool = false) {
        syncFromPlayer(notifyExternalObservers: true, forceNotify: forceWidgetSync)
    }

    func audioSessionDiagnostics() -> AudioSessionCoordinator.DiagnosticsSnapshot {
        audioSessionCoordinator.currentDiagnostics()
    }

    // MARK: - Queue Management

    func enqueueNext(_ track: TrackItem) async throws {
        try ensureCanPlay()
        if player.queue.entries.isEmpty {
            try await play(tracks: [track], startingAt: 0)
            return
        }
        guard let song = try await resolveSongs(from: [track]).first else {
            throw MusicServiceError.itemUnavailable
        }
        try await player.queue.insert(song, position: .afterCurrentEntry)
        syncFromPlayer()
    }

    func enqueueLater(_ track: TrackItem) async throws {
        try ensureCanPlay()
        if player.queue.entries.isEmpty {
            try await play(tracks: [track], startingAt: 0)
            return
        }
        guard let song = try await resolveSongs(from: [track]).first else {
            throw MusicServiceError.itemUnavailable
        }
        try await player.queue.insert(song, position: .tail)
        syncFromPlayer()
    }

    func playQueueItem(at index: Int) async throws {
        let items = snapshot.queueItems
        guard items.indices.contains(index) else { return }
        try await play(tracks: items, startingAt: index)
    }

    func moveQueueItem(from source: IndexSet, to destination: Int) async throws {
        var items = snapshot.queueItems
        guard !items.isEmpty else { return }
        let activeID = snapshot.currentTrack?.id
        items.move(fromOffsets: source, toOffset: destination)
        let targetIndex = items.firstIndex(where: { $0.id == activeID }) ?? 0
        try await rebuildQueuePreservingPlayback(items: items, activeIndex: targetIndex)
    }

    func removeQueueItems(at offsets: IndexSet) async throws {
        var items = snapshot.queueItems
        guard !items.isEmpty else { return }
        let activeID = snapshot.currentTrack?.id
        items.remove(atOffsets: offsets)
        if items.isEmpty {
            try await clearUpNext(includeCurrent: true)
            return
        }
        let targetIndex = items.firstIndex(where: { $0.id == activeID }) ?? 0
        try await rebuildQueuePreservingPlayback(items: items, activeIndex: targetIndex)
    }

    func clearUpNext() async throws {
        try await clearUpNext(includeCurrent: false)
    }

    private func clearUpNext(includeCurrent: Bool) async throws {
        if includeCurrent || snapshot.currentTrack == nil {
            player.pause()
            player.queue = []
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }

        if let current = snapshot.currentTrack {
            let currentIdx = snapshot.currentQueueIndex ?? 0
            try await rebuildQueuePreservingPlayback(items: [current], activeIndex: min(0, currentIdx))
        }
    }

    private func rebuildQueuePreservingPlayback(items: [TrackItem], activeIndex: Int) async throws {
        let wasPlaying = player.state.playbackStatus == .playing
        let savedTime = player.playbackTime
        let songs = try await resolveSongs(from: items)
        guard !songs.isEmpty else {
            player.queue = []
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }
        let startSong = songs.indices.contains(activeIndex) ? songs[activeIndex] : songs[0]
        player.queue = ApplicationMusicPlayer.Queue(for: songs, startingAt: startSong)
        if wasPlaying {
            try await playQueuePrepared()
            if savedTime > 0 {
                player.playbackTime = savedTime
            }
        } else {
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
        }
    }

    // MARK: - PlaybackIntentHandling (Widget / Control Center / Action Button)

    func setPlaybackStateFromIntent(isPlaying: Bool) async throws {
        if isPlaying {
            if player.state.playbackStatus == .playing {
                syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
                return
            }
            if player.queue.entries.isEmpty {
                let lastSnapshot = SharedNowPlayingStore.shared.loadSnapshot()
                guard let lastTrackID = lastSnapshot.trackID else {
                    throw PlaybackIntentError.noActiveTrack
                }
                let placeholder = TrackItem(
                    id: lastTrackID,
                    title: lastSnapshot.title,
                    artistName: lastSnapshot.artist,
                    albumTitle: lastSnapshot.albumTitle,
                    duration: lastSnapshot.duration
                )
                try await play(tracks: [placeholder], startingAt: 0)
            } else {
                try ensureCanPlay()
                try audioSessionCoordinator.configurePlaybackSession()
                try await playQueuePrepared()
            }
        } else {
            if player.state.playbackStatus == .playing
                || player.state.playbackStatus == .seekingForward
                || player.state.playbackStatus == .seekingBackward {
                player.pause()
            }
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
        }
    }

    func togglePlayPauseFromIntent() async throws {
        let shouldPlay = player.state.playbackStatus != .playing
        try await setPlaybackStateFromIntent(isPlaying: shouldPlay)
    }

    func skipToNextFromIntent() async throws {
        guard !player.queue.entries.isEmpty else {
            throw PlaybackIntentError.noActiveTrack
        }
        try await skipToNext()
    }

    func skipToPreviousFromIntent() async throws {
        guard !player.queue.entries.isEmpty else {
            throw PlaybackIntentError.noActiveTrack
        }
        try await skipToPrevious()
    }

    func toggleShuffleFromIntent() async throws {
        toggleShuffle()
    }

    func cycleRepeatModeFromIntent() async throws {
        cycleRepeatMode()
    }

    func playPlaylistFromIntent(id: String, isLocalCustom: Bool) async throws {
        try ensureCanPlay()
        if isLocalCustom, let uuid = UUID(uuidString: id) {
            let descriptor = FetchDescriptor<LocalPlaylist>(predicate: #Predicate { $0.id == uuid })
            guard let playlist = try PersistenceController.shared.mainContext.fetch(descriptor).first else {
                throw PlaybackIntentError.playlistNotFound
            }
            let tracks = playlist.sortedTracks.map { $0.toTrackItem() }
            guard !tracks.isEmpty else {
                throw PlaybackIntentError.noActiveTrack
            }
            try await play(tracks: tracks, startingAt: 0)
        } else {
            var request = MusicLibraryRequest<Playlist>()
            request.filter(matching: \.id, equalTo: MusicItemID(id))
            let response = try await request.response()
            guard let mkPlaylist = response.items.first else {
                throw PlaybackIntentError.playlistNotFound
            }
            try await play(playlist: PlaylistItem(playlist: mkPlaylist), startingAt: 0)
        }
    }

    // MARK: - Private Helpers

    private func playQueuePrepared() async throws {
        do {
            try await player.prepareToPlay()
            try await player.play()
            syncFromPlayer()
        } catch {
            logger.error("MusicKit play failed: \(error.localizedDescription)")
            throw MusicServiceError.playbackFailed(error.localizedDescription)
        }
    }

    private func ensureCanPlay() throws {
        guard MusicAuthorization.currentStatus == .authorized else {
            throw MusicServiceError.unauthorized
        }
    }

    /// Resolves `TrackItem`s into playable MusicKit `Song`s, querying library & catalog
    /// for SwiftData `LocalPlaylistTrack` entries that only persist `musicItemID`.
    private func resolveSongs(from tracks: [TrackItem]) async throws -> [Song] {
        var resolvedByID: [String: Song] = [:]
        var missingIDs: [MusicItemID] = []

        for item in tracks {
            if let song = item.song, song.playParameters != nil {
                resolvedByID[item.id] = song
            } else {
                missingIDs.append(MusicItemID(item.id))
            }
        }

        if !missingIDs.isEmpty {
            var libraryRequest = MusicLibraryRequest<Song>()
            libraryRequest.filter(matching: \.id, memberOf: missingIDs)
            if let libraryResponse = try? await libraryRequest.response() {
                for song in libraryResponse.items where song.playParameters != nil {
                    resolvedByID[song.id.rawValue] = song
                }
            }

            let stillMissing = missingIDs.filter { resolvedByID[$0.rawValue] == nil }
            if !stillMissing.isEmpty {
                for start in stride(from: 0, to: stillMissing.count, by: 25) {
                    let end = min(start + 25, stillMissing.count)
                    let batch = Array(stillMissing[start..<end])
                    let catalogRequest = MusicCatalogResourceRequest<Song>(matching: \.id, memberOf: batch)
                    if let catalogResponse = try? await catalogRequest.response() {
                        for song in catalogResponse.items where song.playParameters != nil {
                            resolvedByID[song.id.rawValue] = song
                        }
                    }
                }
            }
        }

        return tracks.compactMap { resolvedByID[$0.id] }
    }

    private func observePlayer() {
        player.state.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncFromPlayer()
            }
            .store(in: &cancellables)

        player.queue.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncFromPlayer()
            }
            .store(in: &cancellables)
    }

    private func observeAudioSessionEvents() {
        audioSessionCoordinator.startObserving { [weak self] event in
            guard let self else { return }
            switch event {
            case .interruptionBegan:
                self.shouldResumeAfterInterruption = (self.player.state.playbackStatus == .playing)
                self.snapshot.status = .interrupted
                self.stopElapsedTicker()
                self.onSnapshotDidChange?(self.snapshot)
            case .interruptionEnded(let shouldResume):
                if shouldResume && self.shouldResumeAfterInterruption {
                    Task {
                        try? await self.playQueuePrepared()
                    }
                } else {
                    self.syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
                }
                self.shouldResumeAfterInterruption = false
            case .routeDisconnected:
                self.pause()
            case .mediaServicesReset:
                self.syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            }
        }
    }

    private func syncFromPlayer(notifyExternalObservers: Bool = true, forceNotify: Bool = false) {
        let mappedStatus = mapPlaybackStatus(player.state.playbackStatus)
        let mappedRepeat = mapRepeatMode(player.state.repeatMode)
        let currentTrack = mapQueueEntry(player.queue.currentEntry)
        let duration = currentTrack?.duration ?? 0
        let elapsed = max(0, min(player.playbackTime, duration > 0 ? duration : player.playbackTime))
        let entries = Array(player.queue.entries)
        let queueItems = entries.compactMap { mapQueueEntry($0) }
        let currentIndex = entries.firstIndex(where: { $0.id == player.queue.currentEntry?.id })

        let updated = PlaybackStateSnapshot(
            currentTrack: currentTrack,
            status: mappedStatus,
            elapsedTime: elapsed,
            duration: duration,
            isShuffleEnabled: (player.state.shuffleMode ?? .off) != .off,
            repeatMode: mappedRepeat,
            queueCount: entries.count,
            queueItems: queueItems,
            currentQueueIndex: currentIndex
        )

        let metadataOrPlayStateChanged =
            updated.currentTrack?.id != snapshot.currentTrack?.id
            || updated.isPlaying != snapshot.isPlaying

        snapshot = updated

        if mappedStatus == .playing {
            startElapsedTicker()
        } else {
            stopElapsedTicker()
        }

        if notifyExternalObservers && (metadataOrPlayStateChanged || forceNotify) {
            onSnapshotDidChange?(updated)
        }
    }

    private func startElapsedTicker() {
        guard timeUpdateTask == nil else { return }
        timeUpdateTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self else { break }
                if self.player.state.playbackStatus == .playing {
                    self.snapshot.elapsedTime = max(0, self.player.playbackTime)
                } else {
                    break
                }
            }
            self?.timeUpdateTask = nil
        }
    }

    private func stopElapsedTicker() {
        timeUpdateTask?.cancel()
        timeUpdateTask = nil
    }

    private func mapQueueEntry(_ entry: MusicPlayer.Queue.Entry?) -> TrackItem? {
        guard let entry else { return nil }
        if let item = entry.item {
            switch item {
            case .song(let song):
                return TrackItem(song: song)
            case .musicVideo(let video):
                return TrackItem(
                    id: video.id.rawValue,
                    title: video.title,
                    artistName: video.artistName,
                    albumTitle: nil,
                    duration: video.duration ?? 0,
                    artwork: video.artwork,
                    song: nil,
                    track: .musicVideo(video),
                    isPlayable: video.playParameters != nil
                )
            @unknown default:
                break
            }
        }
        return TrackItem(
            id: entry.id,
            title: entry.title,
            artistName: entry.subtitle ?? "",
            artwork: entry.artwork,
            isPlayable: true
        )
    }

    private func mapPlaybackStatus(_ status: MusicPlayer.PlaybackStatus) -> PlaybackStatus {
        switch status {
        case .stopped: return .stopped
        case .playing: return .playing
        case .paused: return .paused
        case .interrupted: return .interrupted
        case .seekingForward, .seekingBackward: return .seeking
        @unknown default: return .paused
        }
    }

    private func mapRepeatMode(_ mode: MusicPlayer.RepeatMode?) -> PlaybackRepeatMode {
        switch mode {
        case .all: return .all
        case .one: return .one
        case .none, nil: return .off
        @unknown default: return .off
        }
    }
}

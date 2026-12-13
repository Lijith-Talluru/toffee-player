import Combine
import Foundation
import MediaPlayer
import MusicKit
import Observation
import OSLog
@preconcurrency import SwiftData

/// Live playback engine preferring Toffee Player's native offline `AVAudioPlayer`
/// backend (`LocalAudioPlaybackEngine` + `MPNowPlayingInfoCenter`) with optional
/// `ApplicationMusicPlayer` and `MPMediaPlayer` fallback for system Music items.
@MainActor
@Observable
final class MusicPlaybackService: PlaybackServicing, PlaybackIntentHandling {
    private enum PlaybackBackend {
        case localOffline
        case musicKit
        case mediaPlayer
    }

    private let localEngine = LocalAudioPlaybackEngine()
    private let player = ApplicationMusicPlayer.shared
    private let mpPlayer = MPMusicPlayerController.applicationMusicPlayer
    private let audioSessionCoordinator: AudioSessionCoordinator
    private let logger = Logger(subsystem: "com.personal.vinyl.player", category: "Playback")

    var snapshot: PlaybackStateSnapshot = .empty

    /// Optional callback invoked in Phase 7 to sync App Group widget snapshots.
    var onSnapshotDidChange: ((PlaybackStateSnapshot) -> Void)?

    private var activeBackend: PlaybackBackend = .localOffline
    private var mediaQueueItems: [MPMediaItem] = []
    private var cancellables = Set<AnyCancellable>()
    private var mediaObservers: [NSObjectProtocol] = []
    private var timeUpdateTask: Task<Void, Never>?
    private var shouldResumeAfterInterruption = false

    init(audioSessionCoordinator: AudioSessionCoordinator? = nil) {
        self.audioSessionCoordinator = audioSessionCoordinator ?? AudioSessionCoordinator()
        configureLocalEngineCallbacks()
        observePlayer()
        observeMediaPlayer()
        observeAudioSessionEvents()
        syncFromPlayer(notifyExternalObservers: false)
    }

    private func configureLocalEngineCallbacks() {
        localEngine.onStateChanged = { [weak self] in
            self?.syncFromPlayer()
        }
        localEngine.onRemotePlay = { [weak self] in
            guard let self, self.activeBackend == .localOffline else { return }
            try? self.audioSessionCoordinator.configurePlaybackSession()
            try? self.localEngine.play()
        }
        localEngine.onRemotePause = { [weak self] in
            guard let self, self.activeBackend == .localOffline else { return }
            self.localEngine.pause()
        }
        localEngine.onRemoteTogglePlayPause = { [weak self] in
            guard let self, self.activeBackend == .localOffline else { return }
            Task { try? await self.togglePlayPause() }
        }
        localEngine.onRemoteNext = { [weak self] in
            guard let self, self.activeBackend == .localOffline else { return }
            try? self.localEngine.skipToNext()
        }
        localEngine.onRemotePrevious = { [weak self] in
            guard let self, self.activeBackend == .localOffline else { return }
            try? self.localEngine.skipToPrevious()
        }
        localEngine.onRemoteSeek = { [weak self] targetTime in
            guard let self, self.activeBackend == .localOffline else { return }
            self.localEngine.seek(to: targetTime)
        }
    }

    // MARK: - PlaybackServicing

    func play(track: TrackItem, in queue: [TrackItem]) async throws {
        let items = queue.isEmpty ? [track] : queue
        let startIndex = items.firstIndex(where: { $0.id == track.id }) ?? 0
        try await play(tracks: items, startingAt: startIndex)
    }

    func play(tracks: [TrackItem], startingAt index: Int) async throws {
        guard !tracks.isEmpty else { throw MusicServiceError.itemUnavailable }

        // 1. Prefer Toffee Player's native offline audio files (`AVAudioPlayer`)
        let enrichedTracks = enrichOfflineTracks(tracks)
        if enrichedTracks.contains(where: { $0.localAudioFileName != nil }) {
            try audioSessionCoordinator.configurePlaybackSession()
            if activeBackend == .musicKit {
                player.pause()
            } else if activeBackend == .mediaPlayer {
                mpPlayer.stop()
            }
            activeBackend = .localOffline
            localEngine.setRemoteCommandsEnabled(true)
            try localEngine.play(tracks: enrichedTracks, startingAt: index)
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }

        try ensureCanPlay()

        // 2. Use MediaPlayer directly when tracks come from MPMediaLibrary
        let hasMediaItems = tracks.contains(where: { $0.mediaPersistentID != nil })
        if !hasMediaItems, MusicAuthorization.currentStatus == .authorized {
            do {
                let resolvedSongs = try await resolveSongs(from: tracks)
                if !resolvedSongs.isEmpty {
                    let targetID = tracks.indices.contains(index) ? tracks[index].id : tracks[0].id
                    let startingSong = resolvedSongs.first(where: { $0.id.rawValue == targetID }) ?? resolvedSongs[0]

                    try audioSessionCoordinator.configurePlaybackSession()
                    if activeBackend == .mediaPlayer {
                        mpPlayer.stop()
                    } else if activeBackend == .localOffline {
                        localEngine.setRemoteCommandsEnabled(false)
                        localEngine.stop()
                    }
                    activeBackend = .musicKit
                    player.queue = ApplicationMusicPlayer.Queue(for: resolvedSongs, startingAt: startingSong)
                    try await playQueuePrepared()
                    return
                }
            } catch {
                guard await MediaLibraryBridge.ensureAuthorized() else { throw error }
            }
        }

        let resolvedMedia = resolveMediaItems(from: tracks)
        guard !resolvedMedia.isEmpty else {
            throw MusicServiceError.itemUnavailable
        }
        try await playMediaItems(resolvedMedia, startingAt: index, originalTracks: tracks)
    }

    func play(album: AlbumItem, startingAt trackIndex: Int) async throws {
        if album.id.hasPrefix("offline-album:") {
            let tracks = OfflineMusicLibrary.shared.fetchTracks(for: album)
            try await play(tracks: tracks, startingAt: trackIndex)
            return
        }

        try ensureCanPlay()
        if let mkAlbum = album.album {
            do {
                let detailed = try await mkAlbum.with([.tracks])
                let tracks = detailed.tracks?.map(TrackItem.init(track:)) ?? []
                if tracks.isEmpty {
                    try audioSessionCoordinator.configurePlaybackSession()
                    if activeBackend == .localOffline {
                        localEngine.setRemoteCommandsEnabled(false)
                        localEngine.stop()
                    }
                    activeBackend = .musicKit
                    player.queue = [mkAlbum]
                    try await playQueuePrepared()
                } else {
                    try await play(tracks: tracks, startingAt: trackIndex)
                }
                return
            } catch {
                guard await MediaLibraryBridge.ensureAuthorized() else { throw error }
            }
        }

        let tracks = MediaLibraryBridge.fetchTracks(for: album)
        try await play(tracks: tracks, startingAt: trackIndex)
    }

    func play(playlist: PlaylistItem, startingAt trackIndex: Int) async throws {
        if playlist.source == .localCustom, let uuid = UUID(uuidString: playlist.id) {
            let descriptor = FetchDescriptor<LocalPlaylist>(predicate: #Predicate { $0.id == uuid })
            if let localPlaylist = try? PersistenceController.shared.mainContext.fetch(descriptor).first {
                let tracks = localPlaylist.sortedTracks.map { $0.toTrackItem() }
                try await play(tracks: tracks, startingAt: trackIndex)
                return
            }
        }

        try ensureCanPlay()
        if let mkPlaylist = playlist.playlist {
            do {
                let detailed = try await mkPlaylist.with([.tracks])
                let tracks = detailed.tracks?.map(TrackItem.init(track:)) ?? []
                if tracks.isEmpty {
                    try audioSessionCoordinator.configurePlaybackSession()
                    if activeBackend == .localOffline {
                        localEngine.setRemoteCommandsEnabled(false)
                        localEngine.stop()
                    }
                    activeBackend = .musicKit
                    player.queue = [mkPlaylist]
                    try await playQueuePrepared()
                } else {
                    try await play(tracks: tracks, startingAt: trackIndex)
                }
                return
            } catch {
                guard await MediaLibraryBridge.ensureAuthorized() else { throw error }
            }
        }

        let tracks = MediaLibraryBridge.fetchTracks(for: playlist)
        try await play(tracks: tracks, startingAt: trackIndex)
    }

    func togglePlayPause() async throws {
        switch activeBackend {
        case .localOffline:
            if localEngine.isPlaying {
                pause()
            } else {
                try audioSessionCoordinator.configurePlaybackSession()
                try localEngine.play()
                syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            }
        case .mediaPlayer:
            if mpPlayer.playbackState == .playing {
                pause()
            } else {
                try ensureCanPlay()
                try audioSessionCoordinator.configurePlaybackSession()
                try await mpPlayer.prepareToPlay()
                mpPlayer.play()
                syncFromPlayer()
            }
        case .musicKit:
            if player.state.playbackStatus == .playing {
                pause()
            } else {
                try ensureCanPlay()
                try audioSessionCoordinator.configurePlaybackSession()
                try await playQueuePrepared()
            }
        }
    }

    func pause() {
        switch activeBackend {
        case .localOffline:
            localEngine.pause()
        case .mediaPlayer:
            mpPlayer.pause()
        case .musicKit:
            player.pause()
        }
        syncFromPlayer()
    }

    func skipToNext() async throws {
        switch activeBackend {
        case .localOffline:
            try localEngine.skipToNext()
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
        case .mediaPlayer:
            mpPlayer.skipToNextItem()
            syncFromPlayer()
        case .musicKit:
            try await player.skipToNextEntry()
            syncFromPlayer()
        }
    }

    func skipToPrevious() async throws {
        switch activeBackend {
        case .localOffline:
            try localEngine.skipToPrevious()
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
        case .mediaPlayer:
            if mpPlayer.currentPlaybackTime > 3.0 {
                mpPlayer.currentPlaybackTime = 0
            } else {
                mpPlayer.skipToPreviousItem()
            }
            syncFromPlayer()
        case .musicKit:
            if player.playbackTime > 3.0 {
                player.playbackTime = 0
                syncFromPlayer()
            } else {
                try await player.skipToPreviousEntry()
                syncFromPlayer()
            }
        }
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, snapshot.duration))
        switch activeBackend {
        case .localOffline:
            localEngine.seek(to: clamped)
        case .mediaPlayer:
            mpPlayer.currentPlaybackTime = clamped
        case .musicKit:
            player.playbackTime = clamped
        }
        snapshot.elapsedTime = clamped
        onSnapshotDidChange?(snapshot)
    }

    func toggleShuffle() {
        switch activeBackend {
        case .localOffline:
            localEngine.toggleShuffle()
        case .mediaPlayer:
            mpPlayer.shuffleMode = (mpPlayer.shuffleMode == .off) ? .songs : .off
        case .musicKit:
            let current = player.state.shuffleMode ?? .off
            player.state.shuffleMode = (current == .off) ? .songs : .off
        }
        syncFromPlayer()
    }

    func cycleRepeatMode() {
        switch activeBackend {
        case .localOffline:
            localEngine.cycleRepeatMode()
        case .mediaPlayer:
            switch mpPlayer.repeatMode {
            case .none, .default:
                mpPlayer.repeatMode = .all
            case .all:
                mpPlayer.repeatMode = .one
            case .one:
                mpPlayer.repeatMode = .none
            @unknown default:
                mpPlayer.repeatMode = .none
            }
        case .musicKit:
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
        if snapshot.queueItems.isEmpty {
            try await play(tracks: [track], startingAt: 0)
            return
        }
        let enriched = enrichOfflineTracks([track])[0]
        if activeBackend == .localOffline, enriched.localAudioFileName != nil {
            localEngine.enqueueNext(enriched)
            syncFromPlayer()
            return
        }
        try ensureCanPlay()
        if activeBackend == .mediaPlayer {
            var items = snapshot.queueItems
            let insertAt = min((snapshot.currentQueueIndex ?? 0) + 1, items.count)
            items.insert(track, at: insertAt)
            try await rebuildQueuePreservingPlayback(items: items, activeIndex: snapshot.currentQueueIndex ?? 0)
            return
        }
        guard let song = try await resolveSongs(from: [track]).first else {
            throw MusicServiceError.itemUnavailable
        }
        try await player.queue.insert(song, position: .afterCurrentEntry)
        syncFromPlayer()
    }

    func enqueueLater(_ track: TrackItem) async throws {
        if snapshot.queueItems.isEmpty {
            try await play(tracks: [track], startingAt: 0)
            return
        }
        let enriched = enrichOfflineTracks([track])[0]
        if activeBackend == .localOffline, enriched.localAudioFileName != nil {
            localEngine.enqueueLater(enriched)
            syncFromPlayer()
            return
        }
        try ensureCanPlay()
        if activeBackend == .mediaPlayer {
            var items = snapshot.queueItems
            items.append(track)
            try await rebuildQueuePreservingPlayback(items: items, activeIndex: snapshot.currentQueueIndex ?? 0)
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
            switch activeBackend {
            case .localOffline:
                localEngine.stop()
            case .mediaPlayer:
                mpPlayer.stop()
                mediaQueueItems = []
            case .musicKit:
                player.pause()
                player.queue = []
            }
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }

        if let current = snapshot.currentTrack {
            try await rebuildQueuePreservingPlayback(items: [current], activeIndex: 0)
        }
    }

    private func rebuildQueuePreservingPlayback(items: [TrackItem], activeIndex: Int) async throws {
        if activeBackend == .localOffline {
            try localEngine.replaceQueuePreservingPlayback(items: items, activeIndex: activeIndex)
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }

        if activeBackend == .mediaPlayer {
            let wasPlaying = mpPlayer.playbackState == .playing
            let savedTime = mpPlayer.currentPlaybackTime
            let resolvedMedia = resolveMediaItems(from: items)
            guard !resolvedMedia.isEmpty else {
                mpPlayer.stop()
                mediaQueueItems = []
                syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
                return
            }
            mediaQueueItems = resolvedMedia
            let targetItem = resolvedMedia.indices.contains(activeIndex) ? resolvedMedia[activeIndex] : resolvedMedia[0]
            mpPlayer.setQueue(with: MPMediaItemCollection(items: resolvedMedia))
            mpPlayer.nowPlayingItem = targetItem
            if wasPlaying {
                try await mpPlayer.prepareToPlay()
                mpPlayer.play()
                if savedTime > 0 { mpPlayer.currentPlaybackTime = savedTime }
            }
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            return
        }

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
        let currentlyPlaying = isCurrentlyPlaying
        if isPlaying {
            if currentlyPlaying {
                syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
                return
            }
            let hasActiveQueue: Bool
            switch activeBackend {
            case .localOffline:
                hasActiveQueue = localEngine.hasActiveQueue
            case .mediaPlayer:
                hasActiveQueue = !mediaQueueItems.isEmpty
            case .musicKit:
                hasActiveQueue = !player.queue.entries.isEmpty
            }

            if !hasActiveQueue {
                let lastSnapshot = SharedNowPlayingStore.shared.loadSnapshot()
                if try await startOfflineQueueForIntent(preferredTrackID: lastSnapshot.trackID) {
                    return
                }
                guard let lastTrackID = lastSnapshot.trackID else {
                    throw PlaybackIntentError.noActiveTrack
                }
                let parsedPersistentID = UInt64(lastTrackID.replacingOccurrences(of: "mp-", with: ""))
                let placeholder = TrackItem(
                    id: lastTrackID,
                    title: lastSnapshot.title,
                    artistName: lastSnapshot.artist,
                    albumTitle: lastSnapshot.albumTitle,
                    duration: lastSnapshot.duration,
                    mediaPersistentID: parsedPersistentID
                )
                try await play(tracks: [placeholder], startingAt: 0)
            } else {
                try await togglePlayPause()
            }
        } else {
            if currentlyPlaying {
                pause()
            } else {
                syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
            }
        }
    }

    func togglePlayPauseFromIntent() async throws {
        try await setPlaybackStateFromIntent(isPlaying: !isCurrentlyPlaying)
    }

    func skipToNextFromIntent() async throws {
        if snapshot.queueItems.isEmpty {
            let loaded = try await startOfflineQueueForIntent(preferredTrackID: nil, startingOffset: 1)
            if loaded { return }
            throw PlaybackIntentError.noActiveTrack
        }
        try await skipToNext()
    }

    func skipToPreviousFromIntent() async throws {
        if snapshot.queueItems.isEmpty {
            let loaded = try await startOfflineQueueForIntent(preferredTrackID: nil, startingOffset: 0)
            if loaded { return }
            throw PlaybackIntentError.noActiveTrack
        }
        try await skipToPrevious()
    }

    private func startOfflineQueueForIntent(preferredTrackID: String?, startingOffset: Int = 0) async throws -> Bool {
        OfflineMusicLibrary.shared.seedFavoritePlaylistsIfNeeded()
        await OfflineMusicLibrary.shared.importBundledHindiCollectionIfNeeded()
        _ = await OfflineMusicLibrary.shared.scanDocumentsFolder()

        let offlineTracks = OfflineMusicLibrary.shared.fetchPlayableTracks()
        guard !offlineTracks.isEmpty else { return false }

        let targetIndex: Int
        if let preferredTrackID,
           let matchedIndex = offlineTracks.firstIndex(where: { $0.id == preferredTrackID }) {
            targetIndex = matchedIndex
        } else {
            targetIndex = min(max(0, startingOffset), offlineTracks.count - 1)
        }

        try await play(tracks: offlineTracks, startingAt: targetIndex)
        return true
    }

    func toggleShuffleFromIntent() async throws {
        toggleShuffle()
    }

    func cycleRepeatModeFromIntent() async throws {
        cycleRepeatMode()
    }

    func playPlaylistFromIntent(id: String, isLocalCustom: Bool) async throws {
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
        } else if let rawID = id.hasPrefix("mp-pl-") ? UInt64(id.dropFirst(6)) : nil {
            try ensureCanPlay()
            let playlist = PlaylistItem(
                id: id,
                name: "Playlist",
                source: .appleMusicLibrary,
                isEditable: false,
                mediaPersistentID: rawID
            )
            try await play(playlist: playlist, startingAt: 0)
        } else {
            try ensureCanPlay()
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

    private var isCurrentlyPlaying: Bool {
        switch activeBackend {
        case .localOffline:
            return localEngine.isPlaying
        case .mediaPlayer:
            return mpPlayer.playbackState == .playing
        case .musicKit:
            return player.state.playbackStatus == .playing
        }
    }

    private func enrichOfflineTracks(_ tracks: [TrackItem]) -> [TrackItem] {
        tracks.map { track in
            guard track.localAudioFileName == nil, track.id.hasPrefix("offline:") else {
                return track
            }
            let resolved = OfflineMusicLibrary.resolvePlaybackMetadata(
                forTrackID: track.id,
                fallbackAudioFileName: nil,
                fallbackArtworkFileName: track.localArtworkFileName,
                in: nil
            )
            return TrackItem(
                id: track.id,
                title: track.title,
                artistName: track.artistName,
                albumTitle: track.albumTitle,
                duration: resolved.duration > 0 ? resolved.duration : track.duration,
                artwork: track.artwork,
                mediaPersistentID: track.mediaPersistentID,
                localAudioFileName: resolved.audioFileName,
                localArtworkFileName: resolved.artworkFileName,
                song: track.song,
                track: track.track,
                isPlayable: resolved.audioFileName != nil
            )
        }
    }

    private func playMediaItems(_ items: [MPMediaItem], startingAt index: Int, originalTracks: [TrackItem]) async throws {
        try audioSessionCoordinator.configurePlaybackSession()
        if activeBackend == .musicKit {
            player.pause()
        } else if activeBackend == .localOffline {
            localEngine.setRemoteCommandsEnabled(false)
            localEngine.stop()
        }
        activeBackend = .mediaPlayer
        mediaQueueItems = items

        let targetTitle = originalTracks.indices.contains(index) ? originalTracks[index].title : items[0].title
        let targetItem = items.first(where: { $0.title == targetTitle }) ?? items[0]

        mpPlayer.setQueue(with: MPMediaItemCollection(items: items))
        mpPlayer.nowPlayingItem = targetItem
        do {
            try await mpPlayer.prepareToPlay()
            mpPlayer.play()
            syncFromPlayer(notifyExternalObservers: true, forceNotify: true)
        } catch {
            logger.error("MediaPlayer play failed: \(error.localizedDescription)")
            throw MusicServiceError.playbackFailed(error.localizedDescription)
        }
    }

    private func resolveMediaItems(from tracks: [TrackItem]) -> [MPMediaItem] {
        var resolved: [MPMediaItem] = []
        for track in tracks {
            if let persistentID = track.mediaPersistentID,
               let item = MediaLibraryBridge.mediaItem(for: persistentID) {
                resolved.append(item)
            } else if track.id.hasPrefix("mp-"),
                      let persistentID = UInt64(track.id.dropFirst(3)),
                      let item = MediaLibraryBridge.mediaItem(for: persistentID) {
                resolved.append(item)
            } else {
                let query = MPMediaQuery.songs()
                query.addFilterPredicate(MPMediaPropertyPredicate(value: track.title, forProperty: MPMediaItemPropertyTitle))
                if let match = query.items?.first(where: { ($0.artist ?? "").localizedCaseInsensitiveContains(track.artistName) })
                    ?? query.items?.first {
                    resolved.append(match)
                }
            }
        }
        return resolved
    }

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
        guard MusicAuthorization.currentStatus == .authorized
            || MPMediaLibrary.authorizationStatus() == .authorized else {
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
                guard let self, self.activeBackend == .musicKit else { return }
                self.syncFromPlayer()
            }
            .store(in: &cancellables)

        player.queue.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.activeBackend == .musicKit else { return }
                self.syncFromPlayer()
            }
            .store(in: &cancellables)
    }

    private func observeMediaPlayer() {
        mpPlayer.beginGeneratingPlaybackNotifications()
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            .MPMusicPlayerControllerPlaybackStateDidChange,
            .MPMusicPlayerControllerNowPlayingItemDidChange
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: mpPlayer, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.activeBackend == .mediaPlayer else { return }
                    self.syncFromPlayer()
                }
            }
            mediaObservers.append(token)
        }
    }

    private func observeAudioSessionEvents() {
        audioSessionCoordinator.startObserving { [weak self] event in
            guard let self else { return }
            switch event {
            case .interruptionBegan:
                self.shouldResumeAfterInterruption = self.isCurrentlyPlaying
                if self.activeBackend == .localOffline {
                    self.localEngine.pause()
                }
                self.snapshot.status = .interrupted
                self.stopElapsedTicker()
                self.onSnapshotDidChange?(self.snapshot)
            case .interruptionEnded(let shouldResume):
                if shouldResume && self.shouldResumeAfterInterruption {
                    Task {
                        switch self.activeBackend {
                        case .localOffline:
                            try? self.audioSessionCoordinator.configurePlaybackSession()
                            try? self.localEngine.play()
                            self.syncFromPlayer()
                        case .mediaPlayer:
                            try? await self.mpPlayer.prepareToPlay()
                            self.mpPlayer.play()
                            self.syncFromPlayer()
                        case .musicKit:
                            try? await self.playQueuePrepared()
                        }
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
        let updated: PlaybackStateSnapshot
        switch activeBackend {
        case .localOffline:
            let duration = localEngine.duration
            let elapsed = max(0, min(localEngine.currentTime, duration > 0 ? duration : localEngine.currentTime))
            updated = PlaybackStateSnapshot(
                currentTrack: localEngine.currentTrack,
                status: localEngine.status,
                elapsedTime: elapsed,
                duration: duration,
                isShuffleEnabled: localEngine.isShuffleEnabled,
                repeatMode: localEngine.repeatMode,
                queueCount: localEngine.queueItems.count,
                queueItems: localEngine.queueItems,
                currentQueueIndex: localEngine.currentIndex
            )
        case .mediaPlayer:
            let mappedStatus = mapMediaPlaybackState(mpPlayer.playbackState)
            let currentTrack = mpPlayer.nowPlayingItem.map(MediaLibraryBridge.trackItem(from:))
            let duration = currentTrack?.duration ?? 0
            let rawTime = mpPlayer.currentPlaybackTime
            let safeTime = (rawTime.isFinite && rawTime >= 0) ? rawTime : 0
            let elapsed = max(0, min(safeTime, duration > 0 ? duration : safeTime))
            let queueItems = mediaQueueItems.map(MediaLibraryBridge.trackItem(from:))
            let activePersistentID = mpPlayer.nowPlayingItem?.persistentID
            let currentIndex = mediaQueueItems.firstIndex(where: { $0.persistentID == activePersistentID })

            updated = PlaybackStateSnapshot(
                currentTrack: currentTrack,
                status: mappedStatus,
                elapsedTime: elapsed,
                duration: duration,
                isShuffleEnabled: mpPlayer.shuffleMode != .off && mpPlayer.shuffleMode != .default,
                repeatMode: mapMediaRepeatMode(mpPlayer.repeatMode),
                queueCount: mediaQueueItems.count,
                queueItems: queueItems,
                currentQueueIndex: currentIndex
            )
        case .musicKit:
            let mappedStatus = mapPlaybackStatus(player.state.playbackStatus)
            let mappedRepeat = mapRepeatMode(player.state.repeatMode)
            let currentTrack = mapQueueEntry(player.queue.currentEntry)
            let duration = currentTrack?.duration ?? 0
            let elapsed = max(0, min(player.playbackTime, duration > 0 ? duration : player.playbackTime))
            let entries = Array(player.queue.entries)
            let queueItems = entries.compactMap { mapQueueEntry($0) }
            let currentIndex = entries.firstIndex(where: { $0.id == player.queue.currentEntry?.id })

            updated = PlaybackStateSnapshot(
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
        }

        let metadataOrPlayStateChanged =
            updated.currentTrack?.id != snapshot.currentTrack?.id
            || updated.isPlaying != snapshot.isPlaying
            || updated.isShuffleEnabled != snapshot.isShuffleEnabled
            || updated.repeatMode != snapshot.repeatMode

        snapshot = updated

        if updated.status == .playing {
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
                if self.isCurrentlyPlaying {
                    let time: TimeInterval
                    switch self.activeBackend {
                    case .localOffline:
                        time = self.localEngine.currentTime
                    case .mediaPlayer:
                        time = self.mpPlayer.currentPlaybackTime
                    case .musicKit:
                        time = self.player.playbackTime
                    }
                    if time.isFinite && time >= 0 {
                        self.snapshot.elapsedTime = time
                    }
                } else {
                    break
                }
            }
            self?.timeUpdateTask = nil
        }
    }

    private func mapMediaPlaybackState(_ state: MPMusicPlaybackState) -> PlaybackStatus {
        switch state {
        case .stopped: return .stopped
        case .playing: return .playing
        case .paused: return .paused
        case .interrupted: return .interrupted
        case .seekingForward, .seekingBackward: return .seeking
        @unknown default: return .paused
        }
    }

    private func mapMediaRepeatMode(_ mode: MPMusicRepeatMode) -> PlaybackRepeatMode {
        switch mode {
        case .all: return .all
        case .one: return .one
        case .none, .default: return .off
        @unknown default: return .off
        }
    }

    private func stopElapsedTicker() {
        timeUpdateTask?.cancel()
        timeUpdateTask = nil
    }

    private func mapQueueEntry(_ entry: MusicKit.MusicPlayer.Queue.Entry?) -> TrackItem? {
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

    private func mapPlaybackStatus(_ status: MusicKit.MusicPlayer.PlaybackStatus) -> PlaybackStatus {
        switch status {
        case .stopped: return .stopped
        case .playing: return .playing
        case .paused: return .paused
        case .interrupted: return .interrupted
        case .seekingForward, .seekingBackward: return .seeking
        @unknown default: return .paused
        }
    }

    private func mapRepeatMode(_ mode: MusicKit.MusicPlayer.RepeatMode?) -> PlaybackRepeatMode {
        switch mode {
        case .all: return .all
        case .one: return .one
        case .none, nil: return .off
        @unknown default: return .off
        }
    }
}

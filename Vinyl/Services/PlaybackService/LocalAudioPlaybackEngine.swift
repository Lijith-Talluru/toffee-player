import AVFoundation
import Foundation
import MediaPlayer
import UIKit

/// Native `AVAudioPlayer` playback engine with `MPNowPlayingInfoCenter` and
/// `MPRemoteCommandCenter` integration so Toffee Player owns the Lock Screen,
/// Control Center, and system Dynamic Island media controls directly.
@MainActor
final class LocalAudioPlaybackEngine: NSObject {
    var onStateChanged: (() -> Void)?
    var onRemotePlay: (() -> Void)?
    var onRemotePause: (() -> Void)?
    var onRemoteTogglePlayPause: (() -> Void)?
    var onRemoteNext: (() -> Void)?
    var onRemotePrevious: (() -> Void)?
    var onRemoteSeek: ((TimeInterval) -> Void)?

    private var audioPlayer: AVAudioPlayer?
    private(set) var queueItems: [TrackItem] = []
    private(set) var currentIndex: Int?
    private(set) var isShuffleEnabled: Bool = false
    private(set) var repeatMode: PlaybackRepeatMode = .off
    private(set) var status: PlaybackStatus = .stopped

    private var remoteCommandsConfigured = false
    private var lastMarkedTrackID: String?

    var currentTrack: TrackItem? {
        guard let currentIndex, queueItems.indices.contains(currentIndex) else { return nil }
        return queueItems[currentIndex]
    }

    var currentTime: TimeInterval {
        guard let audioPlayer else { return 0 }
        let t = audioPlayer.currentTime
        return t.isFinite && t >= 0 ? t : 0
    }

    var duration: TimeInterval {
        if let audioPlayer, audioPlayer.duration.isFinite, audioPlayer.duration > 0 {
            return audioPlayer.duration
        }
        return currentTrack?.duration ?? 0
    }

    var isPlaying: Bool {
        audioPlayer?.isPlaying ?? false
    }

    var hasActiveQueue: Bool {
        !queueItems.isEmpty && currentTrack != nil
    }

    // MARK: - Playback Control

    func play(tracks: [TrackItem], startingAt index: Int) throws {
        let playable = tracks.filter { $0.localAudioFileName != nil }
        guard !playable.isEmpty else {
            throw MusicServiceError.itemUnavailable
        }

        let targetID = tracks.indices.contains(index) ? tracks[index].id : playable[0].id
        let startIndex = playable.firstIndex(where: { $0.id == targetID }) ?? 0

        queueItems = playable
        currentIndex = startIndex
        configureRemoteCommandsIfNeeded()
        try startTrack(at: startIndex, autoPlay: true)
    }

    func play() throws {
        if let player = audioPlayer {
            player.play()
            status = .playing
            publishNowPlayingInfo()
            onStateChanged?()
        } else if let idx = currentIndex, queueItems.indices.contains(idx) {
            try startTrack(at: idx, autoPlay: true)
        } else {
            throw MusicServiceError.itemUnavailable
        }
    }

    func pause() {
        audioPlayer?.pause()
        status = currentTrack == nil ? .stopped : .paused
        publishNowPlayingInfo()
        onStateChanged?()
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        queueItems = []
        currentIndex = nil
        lastMarkedTrackID = nil
        status = .stopped
        clearNowPlayingInfo()
        onStateChanged?()
    }

    func skipToNext() throws {
        guard !queueItems.isEmpty else { return }
        if isShuffleEnabled && queueItems.count > 1 {
            let candidates = queueItems.indices.filter { $0 != currentIndex }
            if let nextIdx = candidates.randomElement() {
                try startTrack(at: nextIdx, autoPlay: true)
                return
            }
        }

        let current = currentIndex ?? 0
        let next = current + 1
        if queueItems.indices.contains(next) {
            try startTrack(at: next, autoPlay: true)
        } else if repeatMode == .all {
            try startTrack(at: 0, autoPlay: true)
        } else {
            audioPlayer?.stop()
            audioPlayer?.currentTime = 0
            status = .paused
            publishNowPlayingInfo()
            onStateChanged?()
        }
    }

    func skipToPrevious() throws {
        guard !queueItems.isEmpty else { return }
        if currentTime > 3.0, let player = audioPlayer {
            player.currentTime = 0
            publishNowPlayingInfo()
            onStateChanged?()
            return
        }

        let current = currentIndex ?? 0
        let prev = current - 1
        if queueItems.indices.contains(prev) {
            try startTrack(at: prev, autoPlay: true)
        } else if repeatMode == .all {
            try startTrack(at: queueItems.count - 1, autoPlay: true)
        } else {
            audioPlayer?.currentTime = 0
            publishNowPlayingInfo()
            onStateChanged?()
        }
    }

    func seek(to time: TimeInterval) {
        guard let player = audioPlayer else { return }
        let clamped = max(0, min(time, duration))
        player.currentTime = clamped
        publishNowPlayingInfo()
        onStateChanged?()
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
        onStateChanged?()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
        onStateChanged?()
    }

    // MARK: - Queue Editing

    func enqueueNext(_ track: TrackItem) {
        guard track.localAudioFileName != nil else { return }
        let insertAt = min((currentIndex ?? -1) + 1, queueItems.count)
        queueItems.insert(track, at: insertAt)
        onStateChanged?()
    }

    func enqueueLater(_ track: TrackItem) {
        guard track.localAudioFileName != nil else { return }
        queueItems.append(track)
        onStateChanged?()
    }

    func replaceQueuePreservingPlayback(items: [TrackItem], activeIndex: Int) throws {
        let localOnly = items.filter { $0.localAudioFileName != nil }
        guard !localOnly.isEmpty else {
            stop()
            return
        }
        let wasPlaying = isPlaying
        let savedTime = currentTime
        let previousID = currentTrack?.id

        queueItems = localOnly
        let resolvedIndex = localOnly.indices.contains(activeIndex) ? activeIndex : 0
        currentIndex = resolvedIndex

        if localOnly[resolvedIndex].id == previousID, audioPlayer != nil {
            onStateChanged?()
            return
        }

        try startTrack(at: resolvedIndex, autoPlay: wasPlaying)
        if savedTime > 0, localOnly[resolvedIndex].id == previousID {
            seek(to: savedTime)
        }
    }

    func setRemoteCommandsEnabled(_ enabled: Bool) {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = enabled
        center.pauseCommand.isEnabled = enabled
        center.togglePlayPauseCommand.isEnabled = enabled
        center.nextTrackCommand.isEnabled = enabled
        center.previousTrackCommand.isEnabled = enabled
        center.changePlaybackPositionCommand.isEnabled = enabled
        if !enabled {
            clearNowPlayingInfo()
        }
    }

    // MARK: - Private Audio Engine

    private func startTrack(at index: Int, autoPlay: Bool) throws {
        guard queueItems.indices.contains(index),
              let fileName = queueItems[index].localAudioFileName else {
            throw MusicServiceError.itemUnavailable
        }

        let fileURL = OfflineMusicLibrary.audioFileURL(for: fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw MusicServiceError.itemUnavailable
        }

        audioPlayer?.stop()
        let newPlayer = try AVAudioPlayer(contentsOf: fileURL)
        newPlayer.delegate = self
        newPlayer.prepareToPlay()
        audioPlayer = newPlayer
        currentIndex = index

        if autoPlay {
            newPlayer.play()
            status = .playing
            let trackID = queueItems[index].id
            if lastMarkedTrackID != trackID {
                lastMarkedTrackID = trackID
                OfflineMusicLibrary.shared.markPlayed(trackID: trackID)
            }
        } else {
            status = .paused
        }

        publishNowPlayingInfo()
        onStateChanged?()
    }

    private func handleTrackFinished(successfully flag: Bool) {
        guard flag else {
            status = .paused
            publishNowPlayingInfo()
            onStateChanged?()
            return
        }

        if repeatMode == .one, let idx = currentIndex {
            try? startTrack(at: idx, autoPlay: true)
            return
        }

        try? skipToNext()
    }

    // MARK: - Lock Screen & Control Center (`MPNowPlayingInfoCenter`)

    func publishNowPlayingInfo() {
        guard let track = currentTrack else {
            clearNowPlayingInfo()
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artistName,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
        ]
        if let album = track.albumTitle, !album.isEmpty {
            info[MPMediaItemPropertyAlbumTitle] = album
        }
        if let artFile = track.localArtworkFileName,
           let artImage = OfflineMusicLibrary.artworkImage(forFileName: artFile) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artImage.size) { _ in
                artImage
            }
        }

        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    private func clearNowPlayingInfo() {
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = nil
        center.playbackState = .stopped
    }

    private func configureRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else {
            setRemoteCommandsEnabled(true)
            return
        }
        remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onRemotePlay?() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onRemotePause?() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onRemoteTogglePlayPause?() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onRemoteNext?() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.onRemotePrevious?() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let targetTime = positionEvent.positionTime
            Task { @MainActor [weak self] in self?.onRemoteSeek?(targetTime) }
            return .success
        }
        setRemoteCommandsEnabled(true)
    }
}

extension LocalAudioPlaybackEngine: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.handleTrackFinished(successfully: flag)
        }
    }
}

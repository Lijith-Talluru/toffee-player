import Foundation

enum PlaybackRepeatMode: String, CaseIterable, Sendable {
    case off
    case all
    case one
}

enum PlaybackStatus: String, Sendable {
    case stopped
    case playing
    case paused
    case interrupted
    case seeking
}

/// Live in-app playback snapshot observed by NowPlaying, MiniPlayer, Queue, and Home.
struct PlaybackStateSnapshot: Sendable, Equatable {
    var currentTrack: TrackItem?
    var status: PlaybackStatus
    var elapsedTime: TimeInterval
    var duration: TimeInterval
    var isShuffleEnabled: Bool
    var repeatMode: PlaybackRepeatMode
    var queueCount: Int
    var queueItems: [TrackItem]
    var currentQueueIndex: Int?

    init(
        currentTrack: TrackItem?,
        status: PlaybackStatus,
        elapsedTime: TimeInterval,
        duration: TimeInterval,
        isShuffleEnabled: Bool,
        repeatMode: PlaybackRepeatMode,
        queueCount: Int,
        queueItems: [TrackItem] = [],
        currentQueueIndex: Int? = nil
    ) {
        self.currentTrack = currentTrack
        self.status = status
        self.elapsedTime = elapsedTime
        self.duration = duration
        self.isShuffleEnabled = isShuffleEnabled
        self.repeatMode = repeatMode
        self.queueCount = queueCount
        self.queueItems = queueItems
        self.currentQueueIndex = currentQueueIndex
    }

    var isPlaying: Bool {
        status == .playing
    }

    var remainingTime: TimeInterval {
        max(0, duration - elapsedTime)
    }

    static let empty = PlaybackStateSnapshot(
        currentTrack: nil,
        status: .stopped,
        elapsedTime: 0,
        duration: 0,
        isShuffleEnabled: false,
        repeatMode: .off,
        queueCount: 0,
        queueItems: [],
        currentQueueIndex: nil
    )
}

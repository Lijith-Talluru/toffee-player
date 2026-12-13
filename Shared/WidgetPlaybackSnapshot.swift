import Foundation

/// Lightweight, serializable playback state shared between the main app and `VinylWidget`.
public struct WidgetPlaybackSnapshot: Codable, Sendable, Equatable {
    public let trackID: String?
    public let title: String
    public let artist: String
    public let albumTitle: String?
    public let isPlaying: Bool
    public let duration: TimeInterval
    public let elapsedTime: TimeInterval
    public let artworkFileName: String?
    public let isShuffleEnabled: Bool
    public let repeatModeRaw: String
    public let updatedAt: Date

    public init(
        trackID: String? = nil,
        title: String,
        artist: String,
        albumTitle: String? = nil,
        isPlaying: Bool,
        duration: TimeInterval = 0,
        elapsedTime: TimeInterval = 0,
        artworkFileName: String? = nil,
        isShuffleEnabled: Bool = false,
        repeatModeRaw: String = "off",
        updatedAt: Date = .now
    ) {
        self.trackID = trackID
        self.title = title
        self.artist = artist
        self.albumTitle = albumTitle
        self.isPlaying = isPlaying
        self.duration = duration
        self.elapsedTime = elapsedTime
        self.artworkFileName = artworkFileName
        self.isShuffleEnabled = isShuffleEnabled
        self.repeatModeRaw = repeatModeRaw
        self.updatedAt = updatedAt
    }

    public var isEmpty: Bool {
        trackID == nil && title.isEmpty
    }

    public var progressFraction: Double {
        guard duration > 0 else { return 0 }
        return min(max(elapsedTime / duration, 0), 1)
    }

    public var timerInterval: ClosedRange<Date>? {
        guard isPlaying, duration > 0 else { return nil }
        let clampedElapsed = max(0, min(elapsedTime, duration))
        let start = updatedAt.addingTimeInterval(-clampedElapsed)
        let end = start.addingTimeInterval(duration)
        guard end > start else { return nil }
        return start...end
    }

    public static let idle = WidgetPlaybackSnapshot(
        trackID: nil,
        title: "Toffee Player",
        artist: "Tap to spin your music",
        albumTitle: nil,
        isPlaying: false,
        duration: 0,
        elapsedTime: 0,
        artworkFileName: nil,
        updatedAt: .now
    )

    #if DEBUG
    public static let previewPlaying = WidgetPlaybackSnapshot(
        trackID: "preview-1",
        title: "Midnight Groove",
        artist: "Nils Frahm",
        albumTitle: "Late Night Sessions",
        isPlaying: true,
        duration: 248,
        elapsedTime: 94,
        artworkFileName: nil,
        updatedAt: .now
    )

    public static let previewPaused = WidgetPlaybackSnapshot(
        trackID: "preview-2",
        title: "Blue in Green",
        artist: "Miles Davis",
        albumTitle: "Kind of Blue",
        isPlaying: false,
        duration: 327,
        elapsedTime: 142,
        artworkFileName: nil,
        updatedAt: .now
    )
    #endif
}

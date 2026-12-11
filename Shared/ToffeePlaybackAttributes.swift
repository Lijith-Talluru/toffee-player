import ActivityKit
import Foundation

/// Shared `ActivityAttributes` contract for Toffee Player's Dynamic Island
/// and Lock Screen Live Activity. Compiled into both `Vinyl` and `VinylWidget`.
public struct ToffeePlaybackAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var trackID: String
        public var title: String
        public var artist: String
        public var albumTitle: String?
        public var isPlaying: Bool
        public var elapsedAtUpdate: TimeInterval
        public var duration: TimeInterval
        public var playbackStartDate: Date?
        public var artworkFileName: String?

        public init(
            trackID: String,
            title: String,
            artist: String,
            albumTitle: String? = nil,
            isPlaying: Bool,
            elapsedAtUpdate: TimeInterval,
            duration: TimeInterval,
            playbackStartDate: Date? = nil,
            artworkFileName: String? = nil
        ) {
            self.trackID = trackID
            self.title = title
            self.artist = artist
            self.albumTitle = albumTitle
            self.isPlaying = isPlaying
            self.elapsedAtUpdate = elapsedAtUpdate
            self.duration = duration
            self.playbackStartDate = playbackStartDate
            self.artworkFileName = artworkFileName
        }

        /// Interval used by `ProgressView(timerInterval:countsDown:)` for zero-wakeups progress rendering.
        public var timerInterval: ClosedRange<Date>? {
            guard isPlaying,
                  duration > 0,
                  let start = playbackStartDate else {
                return nil
            }
            let end = start.addingTimeInterval(duration)
            guard end > start else { return nil }
            return start...end
        }
    }

    public var sessionID: String

    public init(sessionID: String = "toffee-active-session") {
        self.sessionID = sessionID
    }
}

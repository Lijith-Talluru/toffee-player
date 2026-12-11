import ActivityKit
import Foundation
import OSLog

/// Manages a single local ActivityKit Live Activity (`pushType: nil`) for Dynamic Island
/// and Lock Screen playback status, strictly preventing duplicate activities.
@MainActor
final class LiveActivityCoordinator {
    private let logger = Logger(subsystem: "com.personal.vinyl.player", category: "LiveActivity")
    var isEnabled: Bool = true

    func sync(snapshot: PlaybackStateSnapshot, artworkFileName: String?) async {
        guard isEnabled,
              ActivityAuthorizationInfo().areActivitiesEnabled,
              let track = snapshot.currentTrack,
              snapshot.status != .stopped else {
            await endAllActivities()
            return
        }

        let startDate: Date? = snapshot.isPlaying
            ? Date().addingTimeInterval(-max(0, snapshot.elapsedTime))
            : nil

        let state = ToffeePlaybackAttributes.ContentState(
            trackID: track.id,
            title: track.title,
            artist: track.artistName,
            albumTitle: track.albumTitle,
            isPlaying: snapshot.isPlaying,
            elapsedAtUpdate: snapshot.elapsedTime,
            duration: snapshot.duration,
            playbackStartDate: startDate,
            artworkFileName: artworkFileName
        )
        let content = ActivityContent(state: state, staleDate: nil)

        let existing = Activity<ToffeePlaybackAttributes>.activities
        if let active = existing.first {
            // End any extra stale activities so there is strictly at most one active instance.
            for duplicate in existing.dropFirst() {
                await duplicate.end(nil, dismissalPolicy: .immediate)
            }
            await active.update(content)
        } else {
            do {
                _ = try Activity.request(
                    attributes: ToffeePlaybackAttributes(),
                    content: content,
                    pushType: nil
                )
            } catch {
                logger.debug("Live Activity request skipped: \(error.localizedDescription)")
            }
        }
    }

    func endAllActivities() async {
        for activity in Activity<ToffeePlaybackAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

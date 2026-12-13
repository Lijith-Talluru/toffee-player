import Foundation
import Observation

/// Root application state coordinating authorization status, active playback snapshot,
/// and global error banners.
@MainActor
@Observable
final class AppState {
    let router: AppRouter
    let audioSessionCoordinator: AudioSessionCoordinator

    var authorizationState: MusicAuthorizationState = .notDetermined
    var subscriptionCapabilities: SubscriptionCapabilities = .unknown
    var playbackSnapshot: PlaybackStateSnapshot = .empty
    var activeErrorMessage: String?

    init(
        router: AppRouter? = nil,
        audioSessionCoordinator: AudioSessionCoordinator? = nil
    ) {
        self.router = router ?? AppRouter()
        self.audioSessionCoordinator = audioSessionCoordinator ?? AudioSessionCoordinator()
    }

    func presentError(_ error: Error) {
        activeErrorMessage = error.localizedDescription
    }

    func dismissError() {
        activeErrorMessage = nil
    }
}

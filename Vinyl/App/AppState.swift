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
        router: AppRouter = AppRouter(),
        audioSessionCoordinator: AudioSessionCoordinator = AudioSessionCoordinator()
    ) {
        self.router = router
        self.audioSessionCoordinator = audioSessionCoordinator
    }

    func presentError(_ error: Error) {
        activeErrorMessage = error.localizedDescription
    }

    func dismissError() {
        activeErrorMessage = nil
    }
}

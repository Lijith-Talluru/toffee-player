import Foundation
import Observation

/// Dependency container injected into the SwiftUI view hierarchy.
/// Connects live MusicKit authorization, library, playback, and widget sync services.
@MainActor
final class AppDependencies {
    static let liveShared = AppDependencies.makeLiveBaseline()

    let authService: any AuthorizationServicing
    let musicService: any MusicServicing
    let playbackService: any PlaybackServicing
    let widgetSyncCoordinator: WidgetSyncCoordinator?

    init(
        authService: any AuthorizationServicing,
        musicService: any MusicServicing,
        playbackService: any PlaybackServicing,
        widgetSyncCoordinator: WidgetSyncCoordinator? = nil
    ) {
        self.authService = authService
        self.musicService = musicService
        self.playbackService = playbackService
        self.widgetSyncCoordinator = widgetSyncCoordinator
    }

    static func makeLiveBaseline() -> AppDependencies {
        let playbackService = MusicPlaybackService()
        let widgetSync = WidgetSyncCoordinator()

        if !AppGroupConfig.isAppGroupEnabled {
            LocalLoopbackBridgeServer.shared.start()
        }

        playbackService.onSnapshotDidChange = { [weak widgetSync] snapshot in
            widgetSync?.sync(snapshot: snapshot)
        }
        PlaybackIntentBridge.shared.handler = playbackService

        return AppDependencies(
            authService: MusicAuthorizationService(),
            musicService: LiveMusicService(),
            playbackService: playbackService,
            widgetSyncCoordinator: widgetSync
        )
    }

    #if DEBUG
    static func makePreview() -> AppDependencies {
        AppDependencies(
            authService: PreviewAuthorizationService(),
            musicService: PreviewMusicService(),
            playbackService: PreviewPlaybackService()
        )
    }
    #endif
}

import Foundation
import MusicKit
import Observation

/// Live MusicKit authorization and Apple Music subscription status monitor.
@MainActor
@Observable
final class MusicAuthorizationService: AuthorizationServicing {
    var authorizationState: MusicAuthorizationState = .notDetermined
    var subscriptionCapabilities: SubscriptionCapabilities = .unknown

    private var subscriptionTask: Task<Void, Never>?

    init() {
        syncCombinedAuthorizationStatus()
        startObservingSubscription()
    }

    func refreshStatus() async {
        syncCombinedAuthorizationStatus()
        guard authorizationState == .authorized else {
            subscriptionCapabilities = .unknown
            return
        }
        await refreshSubscription()
    }

    func requestAuthorization() async -> MusicAuthorizationState {
        let mkStatus = await MusicAuthorization.request()
        let mpStatus = await MediaLibraryBridge.requestAuthorization()
        syncAuthorizationStatus(mkStatus, mediaLibraryFallback: mpStatus)
        if authorizationState == .authorized {
            await refreshSubscription()
        }
        return authorizationState
    }

    private func refreshSubscription() async {
        do {
            let subscription = try await MusicSubscription.current
            subscriptionCapabilities = SubscriptionCapabilities(
                canPlayCatalogContent: subscription.canPlayCatalogContent,
                hasCloudLibraryEnabled: subscription.hasCloudLibraryEnabled
            )
        } catch {
            subscriptionCapabilities = .unknown
        }
    }

    private func startObservingSubscription() {
        subscriptionTask?.cancel()
        subscriptionTask = Task { [weak self] in
            for await subscription in MusicSubscription.subscriptionUpdates {
                guard !Task.isCancelled else { break }
                self?.subscriptionCapabilities = SubscriptionCapabilities(
                    canPlayCatalogContent: subscription.canPlayCatalogContent,
                    hasCloudLibraryEnabled: subscription.hasCloudLibraryEnabled
                )
            }
        }
    }

    private func syncCombinedAuthorizationStatus() {
        syncAuthorizationStatus(
            MusicAuthorization.currentStatus,
            mediaLibraryFallback: MediaLibraryBridge.currentAuthorizationState()
        )
    }

    private func syncAuthorizationStatus(
        _ status: MusicAuthorization.Status,
        mediaLibraryFallback: MusicAuthorizationState
    ) {
        switch status {
        case .notDetermined:
            authorizationState = mediaLibraryFallback == .authorized ? .authorized : .notDetermined
        case .authorized:
            authorizationState = .authorized
        case .denied:
            authorizationState = mediaLibraryFallback == .authorized ? .authorized : .denied
        case .restricted:
            authorizationState = mediaLibraryFallback == .authorized ? .authorized : .restricted
        @unknown default:
            authorizationState = mediaLibraryFallback == .authorized ? .authorized : .denied
        }
    }
}

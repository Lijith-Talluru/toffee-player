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
        syncAuthorizationStatus(MusicAuthorization.currentStatus)
        startObservingSubscription()
    }

    func refreshStatus() async {
        syncAuthorizationStatus(MusicAuthorization.currentStatus)
        guard authorizationState == .authorized else {
            subscriptionCapabilities = .unknown
            return
        }
        await refreshSubscription()
    }

    func requestAuthorization() async -> MusicAuthorizationState {
        let status = await MusicAuthorization.request()
        syncAuthorizationStatus(status)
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

    private func syncAuthorizationStatus(_ status: MusicAuthorization.Status) {
        switch status {
        case .notDetermined:
            authorizationState = .notDetermined
        case .authorized:
            authorizationState = .authorized
        case .denied:
            authorizationState = .denied
        case .restricted:
            authorizationState = .restricted
        @unknown default:
            authorizationState = .denied
        }
    }
}

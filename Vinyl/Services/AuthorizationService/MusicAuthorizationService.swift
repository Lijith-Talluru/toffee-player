import Foundation
import MusicKit
import Observation

/// Offline-first authorization monitor: Toffee Player's private offline library
/// (`Documents/OfflineMusic`) is always authorized with zero Apple Music developer token popups,
/// while supporting optional on-device `MPMediaLibrary` / MusicKit inspection when explicitly requested.
@MainActor
@Observable
final class MusicAuthorizationService: AuthorizationServicing {
    var authorizationState: MusicAuthorizationState = .authorized
    var subscriptionCapabilities: SubscriptionCapabilities = .unknown

    init() {
        refreshLocalCapabilitiesSnapshot()
    }

    func refreshStatus() async {
        authorizationState = .authorized
        refreshLocalCapabilitiesSnapshot()
    }

    func requestAuthorization() async -> MusicAuthorizationState {
        let mkStatus = await MusicAuthorization.request()
        let mpStatus = await MediaLibraryBridge.requestAuthorization()
        if mkStatus == .authorized {
            await refreshSubscription()
        } else if mpStatus == .authorized {
            subscriptionCapabilities = SubscriptionCapabilities(canPlayCatalogContent: false, hasCloudLibraryEnabled: true)
        }
        authorizationState = .authorized
        return .authorized
    }

    private func refreshLocalCapabilitiesSnapshot() {
        if MusicAuthorization.currentStatus == .authorized {
            Task { await refreshSubscription() }
        } else if MediaLibraryBridge.currentAuthorizationState() == .authorized {
            subscriptionCapabilities = SubscriptionCapabilities(canPlayCatalogContent: false, hasCloudLibraryEnabled: true)
        } else {
            subscriptionCapabilities = .unknown
        }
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
}

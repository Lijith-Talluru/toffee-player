import Foundation
import MusicKit

enum MusicAuthorizationState: String, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
}

struct SubscriptionCapabilities: Sendable, Equatable {
    let canPlayCatalogContent: Bool
    let hasCloudLibraryEnabled: Bool

    static let unknown = SubscriptionCapabilities(
        canPlayCatalogContent: false,
        hasCloudLibraryEnabled: false
    )
}

@MainActor
protocol AuthorizationServicing: AnyObject, Sendable {
    var authorizationState: MusicAuthorizationState { get }
    var subscriptionCapabilities: SubscriptionCapabilities { get }

    func refreshStatus() async
    func requestAuthorization() async -> MusicAuthorizationState
}

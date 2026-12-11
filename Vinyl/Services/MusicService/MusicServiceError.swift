import Foundation

enum MusicServiceError: LocalizedError, Sendable, Equatable {
    case unauthorized
    case subscriptionRequired
    case itemUnavailable
    case playlistReadOnly
    case networkFailure(String)
    case playbackFailed(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Apple Music access has not been granted. Enable Media & Apple Music in Settings."
        case .subscriptionRequired:
            return "An active Apple Music subscription is required to play catalog content."
        case .itemUnavailable:
            return "This track or album is currently unavailable for playback."
        case .playlistReadOnly:
            return "This Apple Music playlist is read-only. Create or duplicate it as a Vinyl custom playlist to edit or reorder tracks."
        case .networkFailure(let detail):
            return "Network error: \(detail)"
        case .playbackFailed(let detail):
            return "Playback failed: \(detail)"
        }
    }
}

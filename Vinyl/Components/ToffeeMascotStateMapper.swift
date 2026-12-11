import Foundation

/// High-level semantic mode controlling Toffee's Rive State Machine inputs.
enum ToffeeMascotMode: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case listening
    case singing
    case dancing
    case sleeping
    case happy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Auto"
        case .listening: return "Listening"
        case .singing: return "Singing"
        case .dancing: return "Dancing"
        case .sleeping: return "Sleeping"
        case .happy: return "Happy"
        }
    }
}

/// Exact inputs bound to `ToffeeStateMachine` inside `toffee_mascot.riv`.
struct ToffeeRiveInputs: Equatable, Sendable {
    var isPlaying: Bool
    var isPaused: Bool
    var isSinging: Bool
    var isDancing: Bool
    var isSleeping: Bool
    /// `0` = Calm, `1` = Happy, `2` = Cozy/Sleepy
    var mood: Double
    /// `0.0 ... 1.0` intensity driving movement speed/scale
    var energy: Double
}

/// Pure mapper translating real playback state and screen context into Rive State Machine inputs.
enum ToffeeMascotStateMapper {
    enum ScreenContext: Sendable {
        case standard
        case onboarding
        case emptyState
        case loading
    }

    static func map(
        snapshot: PlaybackStateSnapshot,
        preferredMode: ToffeeMascotMode = .automatic,
        context: ScreenContext = .standard
    ) -> ToffeeRiveInputs {
        // Empty / Onboarding / Loading states when no music is playing
        if !snapshot.isPlaying && snapshot.status != .paused {
            switch context {
            case .onboarding:
                return ToffeeRiveInputs(
                    isPlaying: false,
                    isPaused: false,
                    isSinging: false,
                    isDancing: false,
                    isSleeping: false,
                    mood: 1,
                    energy: 0.45
                )
            case .emptyState:
                return ToffeeRiveInputs(
                    isPlaying: false,
                    isPaused: false,
                    isSinging: false,
                    isDancing: false,
                    isSleeping: true,
                    mood: 2,
                    energy: 0.15
                )
            case .loading:
                return ToffeeRiveInputs(
                    isPlaying: false,
                    isPaused: false,
                    isSinging: false,
                    isDancing: false,
                    isSleeping: false,
                    mood: 0,
                    energy: 0.35
                )
            case .standard:
                if preferredMode == .sleeping {
                    return ToffeeRiveInputs(
                        isPlaying: false,
                        isPaused: false,
                        isSinging: false,
                        isDancing: false,
                        isSleeping: true,
                        mood: 2,
                        energy: 0.15
                    )
                }
                return ToffeeRiveInputs(
                    isPlaying: false,
                    isPaused: false,
                    isSinging: false,
                    isDancing: false,
                    isSleeping: false,
                    mood: preferredMode == .happy ? 1 : 0,
                    energy: 0.25
                )
            }
        }

        // Paused playback
        if snapshot.status == .paused || snapshot.status == .interrupted {
            return ToffeeRiveInputs(
                isPlaying: false,
                isPaused: true,
                isSinging: false,
                isDancing: false,
                isSleeping: preferredMode == .sleeping,
                mood: preferredMode == .sleeping ? 2 : 0,
                energy: 0.2
            )
        }

        // Actively playing music
        switch preferredMode {
        case .automatic, .listening:
            return ToffeeRiveInputs(
                isPlaying: true,
                isPaused: false,
                isSinging: false,
                isDancing: false,
                isSleeping: false,
                mood: 0,
                energy: 0.55
            )
        case .singing:
            return ToffeeRiveInputs(
                isPlaying: true,
                isPaused: false,
                isSinging: true,
                isDancing: false,
                isSleeping: false,
                mood: 1,
                energy: 0.75
            )
        case .dancing:
            return ToffeeRiveInputs(
                isPlaying: true,
                isPaused: false,
                isSinging: false,
                isDancing: true,
                isSleeping: false,
                mood: 1,
                energy: 0.90
            )
        case .sleeping:
            return ToffeeRiveInputs(
                isPlaying: true,
                isPaused: false,
                isSinging: false,
                isDancing: false,
                isSleeping: true,
                mood: 2,
                energy: 0.20
            )
        case .happy:
            return ToffeeRiveInputs(
                isPlaying: true,
                isPaused: false,
                isSinging: false,
                isDancing: false,
                isSleeping: false,
                mood: 1,
                energy: 0.80
            )
        }
    }
}

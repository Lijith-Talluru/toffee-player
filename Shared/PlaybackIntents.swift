import AppIntents
import Foundation
import WidgetKit

public enum PlaybackIntentError: Error, CustomLocalizedStringResourceConvertible, Sendable {
    case playerUnavailable
    case noActiveTrack
    case playlistNotFound

    public var localizedStringResource: LocalizedStringResource {
        switch self {
        case .playerUnavailable:
            return "Toffee Player is not ready yet. Open the app once to load your music."
        case .noActiveTrack:
            return "No music is currently queued in Toffee Player."
        case .playlistNotFound:
            return "That playlist could not be found in Toffee Player."
        }
    }
}

/// Protocol implemented by the main app's playback service so widget & Action Button
/// `AudioPlaybackIntent`s execute inside the app process.
@MainActor
public protocol PlaybackIntentHandling: AnyObject {
    func setPlaybackStateFromIntent(isPlaying: Bool) async throws
    func togglePlayPauseFromIntent() async throws
    func skipToNextFromIntent() async throws
    func skipToPreviousFromIntent() async throws
    func toggleShuffleFromIntent() async throws
    func cycleRepeatModeFromIntent() async throws
    func playPlaylistFromIntent(id: String, isLocalCustom: Bool) async throws
}

/// Process-local bridge registered by `VinylApp` on launch or background intent wakeup.
@MainActor
public final class PlaybackIntentBridge {
    public static let shared = PlaybackIntentBridge()
    public weak var handler: (any PlaybackIntentHandling)?

    private init() {}

    func requireHandler() throws -> any PlaybackIntentHandling {
        guard let handler else { throw PlaybackIntentError.playerUnavailable }
        return handler
    }
}

@MainActor
private func reloadAllWidgetSurfaces() {
    WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConfig.widgetKind)
    ControlCenter.shared.reloadControls(ofKind: AppGroupConfig.controlWidgetKind)
}

public struct TogglePlayPauseIntent: SetValueIntent, AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Play or Pause"
    public static var description = IntentDescription("Sets playback to playing or paused in Toffee Player.")

    @Parameter(title: "Playing", default: true)
    public var value: Bool

    public init() {}

    public init(value: Bool) {
        self.init()
        self.value = value
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().setPlaybackStateFromIntent(isPlaying: value)
        reloadAllWidgetSurfaces()
        return .result()
    }
}

public struct ToggleWidgetPlaybackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Toggle Playback"
    public static var description = IntentDescription("Toggles play or pause in Toffee Player.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().togglePlayPauseFromIntent()
        reloadAllWidgetSurfaces()
        return .result()
    }
}

public struct NextTrackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Play Next Track"
    public static var description = IntentDescription("Skips to the next track in Toffee Player.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().skipToNextFromIntent()
        reloadAllWidgetSurfaces()
        return .result()
    }
}

public struct PreviousTrackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Play Previous Track"
    public static var description = IntentDescription("Returns to the previous track in Toffee Player.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().skipToPreviousFromIntent()
        reloadAllWidgetSurfaces()
        return .result()
    }
}

public struct ToggleShuffleIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Toggle Shuffle"
    public static var description = IntentDescription("Turns shuffle mode on or off in Toffee Player.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().toggleShuffleFromIntent()
        reloadAllWidgetSurfaces()
        return .result()
    }
}

public struct ToggleRepeatIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Toggle Repeat"
    public static var description = IntentDescription("Cycles repeat mode (Off, All, One) in Toffee Player.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        try await PlaybackIntentBridge.shared.requireHandler().cycleRepeatModeFromIntent()
        reloadAllWidgetSurfaces()
        return .result()
    }
}

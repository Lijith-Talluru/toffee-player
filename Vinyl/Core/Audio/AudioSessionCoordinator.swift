import AVFoundation
import Foundation
import OSLog

/// Coordinates `AVAudioSession` configuration, audio interruptions (calls, Siri),
/// audio route changes (headphones/AirPods disconnected), and media-service resets.
@MainActor
final class AudioSessionCoordinator {
    enum Event: Sendable {
        case interruptionBegan
        case interruptionEnded(shouldResume: Bool)
        case routeDisconnected
        case mediaServicesReset
    }

    struct DiagnosticsSnapshot: Sendable {
        let category: String
        let mode: String
        let outputRouteNames: [String]
        let isOtherAudioPlaying: Bool
        let hasAudioBackgroundMode: Bool
    }

    private let logger = Logger(subsystem: "com.personal.vinyl.player", category: "AudioSession")
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var resetObserver: NSObjectProtocol?
    private var onEvent: (@MainActor (Event) -> Void)?
    private var isConfigured = false

    func configurePlaybackSession() throws {
        let session = AVAudioSession.sharedInstance()
        if !isConfigured || session.category != .playback {
            try session.setCategory(.playback, mode: .default, options: [])
            isConfigured = true
        }
        try session.setActive(true)
        logger.info("AVAudioSession active with .playback category")
    }

    func deactivateSessionIfPossible() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func currentDiagnostics() -> DiagnosticsSnapshot {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs.map { "\($0.portName) (\($0.portType.rawValue))" }
        let bgModes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []

        return DiagnosticsSnapshot(
            category: session.category.rawValue,
            mode: session.mode.rawValue,
            outputRouteNames: outputs,
            isOtherAudioPlaying: session.isOtherAudioPlaying,
            hasAudioBackgroundMode: bgModes.contains("audio")
        )
    }

    func startObserving(onEvent: @escaping @MainActor (Event) -> Void) {
        self.onEvent = onEvent
        stopObserving()

        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        interruptionObserver = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let typeRaw = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else {
                return
            }

            let optionsRaw = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)

            Task { @MainActor in
                switch type {
                case .began:
                    self?.onEvent?(.interruptionBegan)
                case .ended:
                    self?.onEvent?(.interruptionEnded(shouldResume: options.contains(.shouldResume)))
                @unknown default:
                    break
                }
            }
        }

        routeChangeObserver = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let reasonRaw = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else {
                return
            }

            if reason == .oldDeviceUnavailable {
                Task { @MainActor in
                    self?.onEvent?(.routeDisconnected)
                }
            }
        }

        resetObserver = center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isConfigured = false
                try? self?.configurePlaybackSession()
                self?.onEvent?(.mediaServicesReset)
            }
        }
    }

    func stopObserving() {
        let center = NotificationCenter.default
        if let interruptionObserver {
            center.removeObserver(interruptionObserver)
            self.interruptionObserver = nil
        }
        if let routeChangeObserver {
            center.removeObserver(routeChangeObserver)
            self.routeChangeObserver = nil
        }
        if let resetObserver {
            center.removeObserver(resetObserver)
            self.resetObserver = nil
        }
    }
}

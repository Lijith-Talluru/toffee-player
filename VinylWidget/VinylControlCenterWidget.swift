import AppIntents
import SwiftUI
import WidgetKit

/// iOS 18 Control Center quick toggle for Vinyl playback.
struct VinylControlCenterWidget: ControlWidget {
    static let kind: String = AppGroupConfig.controlWidgetKind

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: Self.kind,
            provider: VinylPlaybackControlProvider()
        ) { isPlaying in
            ControlWidgetToggle(
                "Toffee Playback",
                isOn: isPlaying,
                action: TogglePlayPauseIntent()
            ) { active in
                Label(
                    active ? "Playing" : "Paused",
                    systemImage: active ? "pause.fill" : "play.fill"
                )
            }
        }
        .displayName("Toffee Play/Pause")
        .description("Play or pause Toffee Player from Control Center.")
    }
}

private struct VinylPlaybackControlProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        if AppGroupConfig.isAppGroupEnabled {
            return SharedNowPlayingStore.shared.loadSnapshot().isPlaying
        }
        if let live = await LocalLoopbackBridgeClient.fetchSnapshot() {
            return live.isPlaying
        }
        return false
    }
}

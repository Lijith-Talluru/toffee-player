import SwiftUI
import WidgetKit

struct VinylTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetPlaybackSnapshot
    let artworkData: Data?
    var theme: ToffeeWidgetTheme = .singingDark
    var mascotFrameIndex: Int = 0
}

struct VinylTimelineProvider: AppIntentTimelineProvider {
    private let store: any NowPlayingSnapshotStoring

    init(store: any NowPlayingSnapshotStoring = SharedNowPlayingStore.shared) {
        self.store = store
    }

    func placeholder(in context: Context) -> VinylTimelineEntry {
        VinylTimelineEntry(
            date: .now,
            snapshot: WidgetPlaybackSnapshot(
                trackID: "placeholder",
                title: "Saiyaara",
                artist: "Toffee Player",
                albumTitle: "Hindi",
                isPlaying: true,
                duration: 214,
                elapsedTime: 72
            ),
            artworkData: nil,
            theme: .singingDark,
            mascotFrameIndex: 0
        )
    }

    func snapshot(for configuration: ToffeeWidgetConfigurationIntent, in context: Context) async -> VinylTimelineEntry {
        let (snapshot, artwork) = await loadSynchronizedState()
        return VinylTimelineEntry(
            date: .now,
            snapshot: snapshot,
            artworkData: artwork,
            theme: configuration.theme,
            mascotFrameIndex: 0
        )
    }

    func timeline(for configuration: ToffeeWidgetConfigurationIntent, in context: Context) async -> Timeline<VinylTimelineEntry> {
        let (snapshot, artwork) = await loadSynchronizedState()
        let now = Date()

        // When paused or idle, emit one static entry (.never) to conserve WidgetKit budget
        // and never display fake advancing playback progress.
        guard snapshot.isPlaying, snapshot.duration > 0 else {
            let entry = VinylTimelineEntry(
                date: now,
                snapshot: snapshot,
                artworkData: artwork,
                theme: configuration.theme,
                mascotFrameIndex: 0
            )
            return Timeline(entries: [entry], policy: .never)
        }

        let remaining = max(5, snapshot.duration - snapshot.elapsedTime)
        let stepSeconds: TimeInterval = 15
        let stepCount = min(8, max(1, Int(ceil(remaining / stepSeconds))))
        let entries: [VinylTimelineEntry] = (0..<stepCount).map { step in
            let delta = Double(step) * stepSeconds
            let frameSnapshot = WidgetPlaybackSnapshot(
                trackID: snapshot.trackID,
                title: snapshot.title,
                artist: snapshot.artist,
                albumTitle: snapshot.albumTitle,
                isPlaying: true,
                duration: snapshot.duration,
                elapsedTime: min(snapshot.duration, snapshot.elapsedTime + delta),
                artworkFileName: snapshot.artworkFileName,
                isShuffleEnabled: snapshot.isShuffleEnabled,
                repeatModeRaw: snapshot.repeatModeRaw,
                updatedAt: snapshot.updatedAt
            )
            return VinylTimelineEntry(
                date: now.addingTimeInterval(delta),
                snapshot: frameSnapshot,
                artworkData: artwork,
                theme: configuration.theme,
                mascotFrameIndex: step
            )
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func loadSynchronizedState() async -> (WidgetPlaybackSnapshot, Data?) {
        if AppGroupConfig.isAppGroupEnabled {
            let snapshot = store.loadSnapshot()
            let artwork = store.loadArtworkData(for: snapshot)
            return (snapshot, artwork)
        }

        if let liveSnapshot = await LocalLoopbackBridgeClient.fetchSnapshot() {
            var artwork: Data? = store.loadArtworkData(for: liveSnapshot)
            if artwork == nil, liveSnapshot.artworkFileName != nil {
                artwork = await LocalLoopbackBridgeClient.fetchArtwork()
            }
            try? store.save(liveSnapshot, artworkJPEGData: artwork)
            return (liveSnapshot, artwork)
        }

        // Loopback unreachable (main app suspended/closed): return cached paused state
        // without faking live playback or advancing progress.
        let cached = store.loadSnapshot()
        if cached.isEmpty {
            return (.idle, nil)
        }
        let artwork = store.loadArtworkData(for: cached)
        if cached.isPlaying {
            let clamped = WidgetPlaybackSnapshot(
                trackID: cached.trackID,
                title: cached.title,
                artist: cached.artist,
                albumTitle: cached.albumTitle,
                isPlaying: false,
                duration: cached.duration,
                elapsedTime: cached.elapsedTime,
                artworkFileName: cached.artworkFileName,
                isShuffleEnabled: cached.isShuffleEnabled,
                repeatModeRaw: cached.repeatModeRaw,
                updatedAt: cached.updatedAt
            )
            return (clamped, artwork)
        }
        return (cached, artwork)
    }
}

struct VinylNowPlayingWidget: Widget {
    let kind: String = AppGroupConfig.widgetKind

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: ToffeeWidgetConfigurationIntent.self,
            provider: VinylTimelineProvider()
        ) { entry in
            VinylWidgetFamilyRouterView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetPalette.background(entry.theme)
                }
        }
        .configurationDisplayName("Toffee Player")
        .description("Singing, Sleepy, Cozy Paper & Dreaming Sakura Toffee widgets with controls.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct VinylWidgetFamilyRouterView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VinylTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                VinylWidgetSmallView(entry: entry)
            case .systemMedium:
                VinylWidgetMediumView(entry: entry)
            case .systemLarge:
                VinylWidgetLargeView(entry: entry)
            default:
                VinylWidgetMediumView(entry: entry)
            }
        }
        .widgetURL(AppGroupConfig.nowPlayingDeepLinkURL)
    }
}

#if DEBUG
#Preview("Singing Dark", as: .systemMedium) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil, theme: .singingDark)
}

#Preview("Sleepy Dark", as: .systemMedium) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil, theme: .sleepyDark)
}

#Preview("Cozy Paper", as: .systemMedium) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil, theme: .cozyPaper)
}

#Preview("Dreaming Sakura", as: .systemMedium) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil, theme: .dreamingDark)
}

#Preview("Small Singing", as: .systemSmall) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil, theme: .singingDark)
}

#Preview("Small Cozy Paper", as: .systemSmall) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPaused, artworkData: nil, theme: .cozyPaper)
}
#endif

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
        let snapshot = store.loadSnapshot()
        let artwork = store.loadArtworkData(for: snapshot)
        return VinylTimelineEntry(
            date: .now,
            snapshot: snapshot,
            artworkData: artwork,
            theme: configuration.theme,
            mascotFrameIndex: 0
        )
    }

    func timeline(for configuration: ToffeeWidgetConfigurationIntent, in context: Context) async -> Timeline<VinylTimelineEntry> {
        let snapshot = store.loadSnapshot()
        let artwork = store.loadArtworkData(for: snapshot)
        let now = Date()

        let stepSeconds: TimeInterval = 5
        let entries: [VinylTimelineEntry] = (0..<24).map { step in
            let frameSnapshot = WidgetPlaybackSnapshot(
                trackID: snapshot.trackID,
                title: snapshot.title,
                artist: snapshot.artist,
                albumTitle: snapshot.albumTitle,
                isPlaying: snapshot.isPlaying,
                duration: snapshot.duration,
                elapsedTime: snapshot.isPlaying && snapshot.duration > 0
                    ? min(snapshot.duration, snapshot.elapsedTime + Double(step) * stepSeconds)
                    : snapshot.elapsedTime,
                artworkFileName: snapshot.artworkFileName,
                updatedAt: snapshot.updatedAt
            )
            return VinylTimelineEntry(
                date: now.addingTimeInterval(Double(step) * stepSeconds),
                snapshot: frameSnapshot,
                artworkData: artwork,
                theme: configuration.theme,
                mascotFrameIndex: step
            )
        }
        return Timeline(entries: entries, policy: .atEnd)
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

import SwiftUI
import WidgetKit

struct VinylTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetPlaybackSnapshot
    let artworkData: Data?
}

struct VinylTimelineProvider: TimelineProvider {
    private let store: any NowPlayingSnapshotStoring

    init(store: any NowPlayingSnapshotStoring = SharedNowPlayingStore.shared) {
        self.store = store
    }

    func placeholder(in context: Context) -> VinylTimelineEntry {
        VinylTimelineEntry(
            date: .now,
            snapshot: WidgetPlaybackSnapshot(
                trackID: "placeholder",
                title: "Midnight Groove",
                artist: "Nils Frahm",
                albumTitle: "Late Night Sessions",
                isPlaying: true,
                duration: 248,
                elapsedTime: 94
            ),
            artworkData: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (VinylTimelineEntry) -> Void) {
        let snapshot = store.loadSnapshot()
        let artwork = store.loadArtworkData(for: snapshot)
        completion(VinylTimelineEntry(date: .now, snapshot: snapshot, artworkData: artwork))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VinylTimelineEntry>) -> Void) {
        let snapshot = store.loadSnapshot()
        let artwork = store.loadArtworkData(for: snapshot)
        let entry = VinylTimelineEntry(date: .now, snapshot: snapshot, artworkData: artwork)
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct VinylNowPlayingWidget: Widget {
    let kind: String = AppGroupConfig.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VinylTimelineProvider()) { entry in
            VinylWidgetFamilyRouterView(entry: entry)
                .containerBackground(for: .widget) {
                    Color("WidgetBackground")
                }
        }
        .configurationDisplayName("Toffee Player")
        .description("Matte vinyl record widget with album artwork and playback controls.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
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
            @unknown default:
                VinylWidgetMediumView(entry: entry)
            }
        }
        .widgetURL(AppGroupConfig.nowPlayingDeepLinkURL)
    }
}

#if DEBUG
#Preview("Small", as: .systemSmall) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil)
    VinylTimelineEntry(date: .now, snapshot: .previewPaused, artworkData: nil)
}

#Preview("Medium", as: .systemMedium) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil)
}

#Preview("Large", as: .systemLarge) {
    VinylNowPlayingWidget()
} timeline: {
    VinylTimelineEntry(date: .now, snapshot: .previewPlaying, artworkData: nil)
}
#endif

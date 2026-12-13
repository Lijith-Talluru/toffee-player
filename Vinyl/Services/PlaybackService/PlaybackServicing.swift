import Foundation

@MainActor
protocol PlaybackServicing: AnyObject, Sendable {
    var snapshot: PlaybackStateSnapshot { get }

    func play(track: TrackItem, in queue: [TrackItem]) async throws
    func play(tracks: [TrackItem], startingAt index: Int) async throws
    func play(album: AlbumItem, startingAt trackIndex: Int) async throws
    func play(playlist: PlaylistItem, startingAt trackIndex: Int) async throws

    func togglePlayPause() async throws
    func pause()
    func skipToNext() async throws
    func skipToPrevious() async throws
    func seek(to time: TimeInterval)
    func toggleShuffle()
    func cycleRepeatMode()
    func refreshFromSystemState(forceWidgetSync: Bool)

    // Queue management
    func enqueueNext(_ track: TrackItem) async throws
    func enqueueLater(_ track: TrackItem) async throws
    func playQueueItem(at index: Int) async throws
    func moveQueueItem(from source: IndexSet, to destination: Int) async throws
    func removeQueueItems(at offsets: IndexSet) async throws
    func clearUpNext() async throws
}

extension PlaybackServicing {
    func refreshFromSystemState(forceWidgetSync: Bool = false) {}
    func enqueueNext(_ track: TrackItem) async throws {}
    func enqueueLater(_ track: TrackItem) async throws {}
    func playQueueItem(at index: Int) async throws {}
    func moveQueueItem(from source: IndexSet, to destination: Int) async throws {}
    func removeQueueItems(at offsets: IndexSet) async throws {}
    func clearUpNext() async throws {}
}

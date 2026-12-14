import Foundation
import MusicKit
import OSLog
import UIKit
import WidgetKit

/// Bridges live playback updates from `MusicPlaybackService` to `SharedNowPlayingStore`,
/// `WidgetCenter`, `ControlCenter`, and `LiveActivityCoordinator`.
@MainActor
final class WidgetSyncCoordinator {
    private let store: any NowPlayingSnapshotStoring
    let liveActivityCoordinator: LiveActivityCoordinator
    private let logger = Logger(subsystem: "com.personal.vinyl.player", category: "WidgetSync")

    private var activeSyncTask: Task<Void, Never>?
    private var cachedTrackID: String?
    private var cachedArtworkFileName: String?
    private var cachedArtworkData: Data?

    init(
        store: any NowPlayingSnapshotStoring = SharedNowPlayingStore.shared,
        liveActivityCoordinator: LiveActivityCoordinator? = nil
    ) {
        self.store = store
        self.liveActivityCoordinator = liveActivityCoordinator ?? LiveActivityCoordinator()
    }

    func sync(snapshot: PlaybackStateSnapshot) {
        persistImmediateMetadata(for: snapshot)
        activeSyncTask?.cancel()
        activeSyncTask = Task { [weak self] in
            await self?.performSync(for: snapshot)
        }
    }

    private func persistImmediateMetadata(for snapshot: PlaybackStateSnapshot) {
        guard let track = snapshot.currentTrack else {
            cachedTrackID = nil
            cachedArtworkFileName = nil
            cachedArtworkData = nil
            try? store.save(.idle, artworkJPEGData: nil)
            LocalLoopbackBridgeServer.shared.update(snapshot: .idle, artworkData: nil)
            return
        }

        let isSameTrack = (cachedTrackID == track.id)
        let existingArtworkFileName = isSameTrack ? cachedArtworkFileName : nil
        let existingArtworkData = isSameTrack ? cachedArtworkData : nil
        let immediateSnapshot = makeWidgetSnapshot(
            from: snapshot,
            track: track,
            artworkFileName: existingArtworkFileName
        )
        try? store.save(immediateSnapshot, artworkJPEGData: nil)
        LocalLoopbackBridgeServer.shared.update(snapshot: immediateSnapshot, artworkData: existingArtworkData)
    }

    private func makeWidgetSnapshot(
        from snapshot: PlaybackStateSnapshot,
        track: TrackItem,
        artworkFileName: String?
    ) -> WidgetPlaybackSnapshot {
        WidgetPlaybackSnapshot(
            trackID: track.id,
            title: track.title,
            artist: track.artistName,
            albumTitle: track.albumTitle,
            isPlaying: snapshot.isPlaying,
            duration: snapshot.duration,
            elapsedTime: snapshot.elapsedTime,
            artworkFileName: artworkFileName,
            isShuffleEnabled: snapshot.isShuffleEnabled,
            repeatModeRaw: snapshot.repeatMode.rawValue,
            updatedAt: .now
        )
    }

    private func performSync(for snapshot: PlaybackStateSnapshot) async {
        guard let track = snapshot.currentTrack else {
            cachedTrackID = nil
            cachedArtworkFileName = nil
            cachedArtworkData = nil
            try? store.save(.idle, artworkJPEGData: nil)
            LocalLoopbackBridgeServer.shared.update(snapshot: .idle, artworkData: nil)
            reloadWidgets()
            await liveActivityCoordinator.endAllActivities()
            return
        }

        var artworkData: Data?
        var artworkFileName: String?

        if cachedTrackID == track.id, let existingFileName = cachedArtworkFileName {
            artworkFileName = existingFileName
            artworkData = cachedArtworkData
        } else {
            let sanitizedID = sanitizeFileName(track.id)
            let candidateFileName = "art-\(sanitizedID).jpg"
            if let downloaded = await fetchDownsampledArtworkJPEG(for: track) {
                artworkData = downloaded
                artworkFileName = candidateFileName
                cachedTrackID = track.id
                cachedArtworkFileName = candidateFileName
                cachedArtworkData = downloaded
            } else {
                cachedTrackID = track.id
                cachedArtworkFileName = nil
                cachedArtworkData = nil
            }
        }

        guard !Task.isCancelled else { return }

        let widgetSnapshot = makeWidgetSnapshot(
            from: snapshot,
            track: track,
            artworkFileName: artworkFileName
        )

        do {
            try store.save(widgetSnapshot, artworkJPEGData: artworkData)
        } catch {
            logger.error("Failed to save widget snapshot: \(error.localizedDescription)")
        }

        LocalLoopbackBridgeServer.shared.update(snapshot: widgetSnapshot, artworkData: artworkData)
        reloadWidgets()

        await liveActivityCoordinator.sync(snapshot: snapshot, artworkFileName: artworkFileName)
    }

    private func reloadWidgets() {
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConfig.widgetKind)
        ControlCenter.shared.reloadControls(ofKind: AppGroupConfig.controlWidgetKind)
    }

    private func fetchDownsampledArtworkJPEG(for track: TrackItem) async -> Data? {
        if let localArtFile = track.localArtworkFileName,
           let localData = OfflineMusicLibrary.artworkJPEGData(forFileName: localArtFile) {
            return localData
        }

        if let artwork = track.artwork,
           let url = artwork.url(width: 360, height: 360) {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let image = UIImage(data: data) else {
                    return nil
                }
                return ImageDownsampler.jpegData(from: image, maxDimension: 360, quality: 0.82)
            } catch {
                logger.debug("Artwork fetch skipped: \(error.localizedDescription)")
                return nil
            }
        }

        if let persistentID = track.mediaPersistentID,
           let localImage = MediaLibraryBridge.artworkImage(forMediaItemID: persistentID, size: CGSize(width: 360, height: 360)) {
            return ImageDownsampler.jpegData(from: localImage, maxDimension: 360, quality: 0.82)
        }

        return nil
    }

    private func sanitizeFileName(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return raw.unicodeScalars
            .map { allowed.contains($0) ? Character($0) : "_" }
            .reduce(into: "") { $0.append($1) }
    }
}

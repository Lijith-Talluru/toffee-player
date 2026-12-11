import Foundation

/// Contract for persisting and reading widget Now Playing snapshots and cached artwork.
public protocol NowPlayingSnapshotStoring: Sendable {
    func save(_ snapshot: WidgetPlaybackSnapshot, artworkJPEGData: Data?) throws
    func loadSnapshot() -> WidgetPlaybackSnapshot
    func loadArtworkData(for snapshot: WidgetPlaybackSnapshot) -> Data?
    func clear() throws
}

/// File-backed store reading/writing inside the shared App Group container (or local fallback).
public final class SharedNowPlayingStore: NowPlayingSnapshotStoring, @unchecked Sendable {
    public static let shared = SharedNowPlayingStore()

    private let baseDirectoryURL: URL
    private let fileManager: FileManager
    private let lock = NSLock()
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(
        baseDirectoryURL: URL = AppGroupConfig.sharedContainerURL(),
        fileManager: FileManager = .default
    ) {
        self.baseDirectoryURL = baseDirectoryURL.appendingPathComponent("VinylShared", isDirectory: true)
        self.fileManager = fileManager

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    private var snapshotFileURL: URL {
        baseDirectoryURL.appendingPathComponent("now_playing.json", isDirectory: false)
    }

    private func artworkDirectoryURL() -> URL {
        baseDirectoryURL.appendingPathComponent("Artwork", isDirectory: true)
    }

    public func save(_ snapshot: WidgetPlaybackSnapshot, artworkJPEGData: Data?) throws {
        lock.lock()
        defer { lock.unlock() }

        try fileManager.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true)

        if let artworkJPEGData, let fileName = snapshot.artworkFileName {
            let artDir = artworkDirectoryURL()
            try fileManager.createDirectory(at: artDir, withIntermediateDirectories: true)
            let artURL = artDir.appendingPathComponent(fileName, isDirectory: false)
            try artworkJPEGData.write(to: artURL, options: .atomic)
            pruneOldArtworkFiles(keeping: fileName, in: artDir)
        }

        let data = try encoder.encode(snapshot)
        try data.write(to: snapshotFileURL, options: .atomic)
    }

    public func loadSnapshot() -> WidgetPlaybackSnapshot {
        lock.lock()
        defer { lock.unlock() }

        guard let data = try? Data(contentsOf: snapshotFileURL),
              let snapshot = try? decoder.decode(WidgetPlaybackSnapshot.self, from: data) else {
            return .idle
        }
        return snapshot
    }

    public func loadArtworkData(for snapshot: WidgetPlaybackSnapshot) -> Data? {
        lock.lock()
        defer { lock.unlock() }

        guard let fileName = snapshot.artworkFileName else { return nil }
        let artURL = artworkDirectoryURL().appendingPathComponent(fileName, isDirectory: false)
        return try? Data(contentsOf: artURL)
    }

    public func clear() throws {
        lock.lock()
        defer { lock.unlock() }

        if fileManager.fileExists(atPath: snapshotFileURL.path) {
            try fileManager.removeItem(at: snapshotFileURL)
        }
        let artDir = artworkDirectoryURL()
        if fileManager.fileExists(atPath: artDir.path) {
            try fileManager.removeItem(at: artDir)
        }
    }

    private func pruneOldArtworkFiles(keeping activeFileName: String, in directory: URL) {
        guard let files = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return
        }
        for file in files where file.lastPathComponent != activeFileName {
            try? fileManager.removeItem(at: file)
        }
    }
}

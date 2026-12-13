import AVFoundation
import Foundation
@preconcurrency import SwiftData
import UIKit

enum OfflineMusicError: LocalizedError, Sendable {
    case invalidURL
    case unsupportedAudioFormat
    case downloadNotAudioFile(String)
    case downloadFailed(String)
    case emptyTrackList

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid http or https link to an audio file (.mp3, .m4a, .flac, .wav)."
        case .unsupportedAudioFormat:
            return "Unsupported audio format. Please use MP3, M4A, AAC, FLAC, ALAC, or WAV files."
        case .downloadNotAudioFile(let mime):
            return "This link returned '\(mime)' instead of a direct audio file. Please export or save the .mp3 / .m4a file in the Files app and tap Import Audio Files."
        case .downloadFailed(let detail):
            return "Download failed: \(detail)"
        case .emptyTrackList:
            return "Paste at least one song title (for example: Artist - Song Title)."
        }
    }
}

/// Manages Toffee Player's private offline music folder (`Documents/OfflineMusic`),
/// artwork cache (`Documents/OfflineMusicArtwork`), metadata extraction, file/folder import,
/// direct audio URL downloading, and starter playlist creation.
@MainActor
final class OfflineMusicLibrary {
    static let shared = OfflineMusicLibrary()

    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "flac", "alac", "aiff", "aif", "caf",
    ]

    private let fileManager = FileManager.default
    private var activePreparationTask: Task<Void, Never>?
    private var isScanningDocuments = false

    private init() {}

    /// Single-flight startup & refresh coordinator preventing concurrent imports from
    /// creating duplicate track copies when multiple views load simultaneously.
    func prepareLibrary(in context: ModelContext? = nil) async {
        if let existingTask = activePreparationTask {
            await existingTask.value
            return
        }

        let targetContext = context ?? PersistenceController.shared.mainContext
        let task = Task { @MainActor in
            seedFavoritePlaylistsIfNeeded(in: targetContext)
            await importBundledHindiCollectionIfNeeded(in: targetContext)
            _ = await scanDocumentsFolder(in: targetContext)
            deduplicateOfflineTracks(in: targetContext)
            await fetchMissingCoverArtworkIfNeeded(in: targetContext)
        }
        activePreparationTask = task
        await task.value
        activePreparationTask = nil
    }

    // MARK: - Storage Locations

    static func documentsDirectoryURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    static func audioDirectoryURL() -> URL {
        documentsDirectoryURL().appendingPathComponent("OfflineMusic", isDirectory: true)
    }

    static func artworkDirectoryURL() -> URL {
        documentsDirectoryURL().appendingPathComponent("OfflineMusicArtwork", isDirectory: true)
    }

    static func audioFileURL(for fileName: String) -> URL {
        audioDirectoryURL().appendingPathComponent(fileName, isDirectory: false)
    }

    static func artworkFileURL(for fileName: String) -> URL {
        artworkDirectoryURL().appendingPathComponent(fileName, isDirectory: false)
    }

    static func artworkImage(forFileName fileName: String) -> UIImage? {
        let url = artworkFileURL(for: fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    static func artworkJPEGData(forFileName fileName: String) -> Data? {
        try? Data(contentsOf: artworkFileURL(for: fileName))
    }

    static func resolvePlaybackMetadata(
        forTrackID trackID: String,
        fallbackAudioFileName: String?,
        fallbackArtworkFileName: String?,
        in context: ModelContext?
    ) -> (audioFileName: String?, artworkFileName: String?, duration: TimeInterval) {
        guard trackID.hasPrefix("offline:") else {
            return (fallbackAudioFileName, fallbackArtworkFileName, 0)
        }
        let targetContext = context ?? PersistenceController.shared.mainContext
        let descriptor = FetchDescriptor<OfflineTrack>(predicate: #Predicate { $0.trackKey == trackID })
        if let matched = try? targetContext.fetch(descriptor).first {
            return (
                matched.fileName.isEmpty ? nil : matched.fileName,
                matched.artworkFileName ?? fallbackArtworkFileName,
                matched.duration
            )
        }
        return (fallbackAudioFileName, fallbackArtworkFileName, 0)
    }

    private func ensureDirectories() throws {
        try fileManager.createDirectory(at: Self.audioDirectoryURL(), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: Self.artworkDirectoryURL(), withIntermediateDirectories: true)
    }

    // MARK: - Scanning & Importing

    /// Scans `Documents` and `Documents/Inbox` for audio files dropped via Files or Finder USB sync,
    /// indexes existing tracks in `OfflineMusic`, and reconciles any unlinked playlist placeholders.
    @discardableResult
    func scanDocumentsFolder(in context: ModelContext? = nil) async -> [OfflineTrack] {
        guard !isScanningDocuments else { return [] }
        isScanningDocuments = true
        defer { isScanningDocuments = false }

        let targetContext = context ?? PersistenceController.shared.mainContext
        try? ensureDirectories()

        let existingTracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        var knownFiles = Set(existingTracks.map(\.fileName).filter { !$0.isEmpty })
        var imported: [OfflineTrack] = []

        // 1. Move any audio files dropped directly in Documents/ or Documents/Inbox/ into OfflineMusic/
        let docsRoot = Self.documentsDirectoryURL()
        let dropLocations = [
            docsRoot,
            docsRoot.appendingPathComponent("Inbox", isDirectory: true),
        ]

        for folder in dropLocations {
            guard let items = try? fileManager.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for fileURL in items {
                let ext = fileURL.pathExtension.lowercased()
                guard Self.supportedExtensions.contains(ext) else { continue }
                if let track = try? await ingestAudioFile(from: fileURL, moveOriginal: true, sourceURLString: nil, in: targetContext) {
                    knownFiles.insert(track.fileName)
                    imported.append(track)
                }
            }
        }

        // 2. Index any unindexed audio files already placed inside Documents/OfflineMusic/
        if let storedItems = try? fileManager.contentsOfDirectory(
            at: Self.audioDirectoryURL(),
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for fileURL in storedItems {
                let ext = fileURL.pathExtension.lowercased()
                guard Self.supportedExtensions.contains(ext) else { continue }
                let storedName = fileURL.lastPathComponent
                guard !knownFiles.contains(storedName) else { continue }
                if let track = try? await registerExistingStoredFile(at: fileURL, sourceURLString: nil, in: targetContext) {
                    knownFiles.insert(track.fileName)
                    imported.append(track)
                }
            }
        }

        return imported
    }

    /// Imports user-picked audio files or folders from the iOS Files picker.
    func importPickedURLs(_ urls: [URL], in context: ModelContext? = nil) async throws -> [OfflineTrack] {
        let targetContext = context ?? PersistenceController.shared.mainContext
        try ensureDirectories()

        var discoveredAudioFiles: [(url: URL, cleanupScopeURL: URL?)] = []

        for pickedURL in urls {
            let scoped = pickedURL.startAccessingSecurityScopedResource()
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: pickedURL.path, isDirectory: &isDirectory), isDirectory.boolValue {
                if let enumerator = fileManager.enumerator(
                    at: pickedURL,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    for case let fileURL as URL in enumerator {
                        if Self.supportedExtensions.contains(fileURL.pathExtension.lowercased()) {
                            discoveredAudioFiles.append((fileURL, scoped ? pickedURL : nil))
                        }
                    }
                }
            } else if Self.supportedExtensions.contains(pickedURL.pathExtension.lowercased()) {
                discoveredAudioFiles.append((pickedURL, scoped ? pickedURL : nil))
            } else if scoped {
                pickedURL.stopAccessingSecurityScopedResource()
            }
        }

        guard !discoveredAudioFiles.isEmpty else {
            throw OfflineMusicError.unsupportedAudioFormat
        }

        var imported: [OfflineTrack] = []
        var activeScopes = Set<URL>()
        for entry in discoveredAudioFiles {
            if let scope = entry.cleanupScopeURL {
                activeScopes.insert(scope)
            }
        }
        defer {
            for scope in activeScopes {
                scope.stopAccessingSecurityScopedResource()
            }
        }

        for entry in discoveredAudioFiles {
            let track = try await ingestAudioFile(
                from: entry.url,
                moveOriginal: false,
                sourceURLString: nil,
                in: targetContext
            )
            imported.append(track)
        }

        return imported
    }

    /// Downloads a direct DRM-free audio file URL (`.mp3`, `.m4a`, `.flac`, `.wav`) into `Documents/OfflineMusic/`.
    func downloadAudio(
        from rawURLString: String,
        customTitle: String? = nil,
        customArtist: String? = nil,
        in context: ModelContext? = nil
    ) async throws -> OfflineTrack {
        let trimmed = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw OfflineMusicError.invalidURL
        }

        let targetContext = context ?? PersistenceController.shared.mainContext
        try ensureDirectories()

        let (tempURL, response): (URL, URLResponse)
        do {
            (tempURL, response) = try await URLSession.shared.download(from: url)
        } catch {
            throw OfflineMusicError.downloadFailed(error.localizedDescription)
        }

        defer { try? fileManager.removeItem(at: tempURL) }

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw OfflineMusicError.downloadFailed("HTTP \(code)")
        }

        let mimeType = (http.mimeType ?? "").lowercased()
        let pathExt = url.pathExtension.lowercased()
        let suggestedFilename = response.suggestedFilename ?? ""
        let suggestedExt = (suggestedFilename as NSString).pathExtension.lowercased()
        let resolvedExt = inferAudioExtension(mimeType: mimeType, urlExt: pathExt, suggestedExt: suggestedExt)

        if mimeType.contains("text/html") || mimeType.contains("application/xhtml") || resolvedExt == nil {
            throw OfflineMusicError.downloadNotAudioFile(mimeType.isEmpty ? "non-audio response" : mimeType)
        }

        let cleanTitle = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = customArtist?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawSuggestedStem = (suggestedFilename as NSString).deletingPathExtension
        let suggestedStem = (cleanTitle?.isEmpty == false ? cleanTitle : nil)
            ?? (rawSuggestedStem.isEmpty ? nil : rawSuggestedStem)
            ?? url.deletingPathExtension().lastPathComponent
        let baseStem = sanitizeFileStem(suggestedStem.isEmpty ? "Downloaded Track" : suggestedStem)
        let destinationName = uniqueFileName(stem: baseStem, ext: resolvedExt ?? "mp3")
        let destinationURL = Self.audioFileURL(for: destinationName)

        try fileManager.moveItem(at: tempURL, to: destinationURL)

        let track = try await registerExistingStoredFile(
            at: destinationURL,
            overrideTitle: (cleanTitle?.isEmpty == false ? cleanTitle : nil),
            overrideArtist: (cleanArtist?.isEmpty == false ? cleanArtist : nil),
            sourceURLString: trimmed,
            in: targetContext
        )
        return track
    }

    // MARK: - Favorite Tracklist Starter Playlists

    struct StarterPlaylistSummary {
        let playlist: LocalPlaylist
        let totalEntries: Int
        let linkedPlayableCount: Int
    }

    /// Parses a newline-separated list of favorite songs (`Artist - Title` or `Title`), creates a
    /// `LocalPlaylist`, links any matching already-imported offline songs automatically, and adds
    /// placeholders for remaining songs so importing matching files later links them automatically.
    func createStarterPlaylist(
        named name: String,
        from rawTrackList: String,
        in context: ModelContext? = nil
    ) throws -> StarterPlaylistSummary {
        let targetContext = context ?? PersistenceController.shared.mainContext
        let lines = Self.parseTrackLines(from: rawTrackList)
        guard !lines.isEmpty else {
            throw OfflineMusicError.emptyTrackList
        }

        let cleanPlaylistName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlistTitle = cleanPlaylistName.isEmpty ? "My Favorites" : cleanPlaylistName
        let playlist = LocalPlaylist(
            name: playlistTitle,
            summary: "Offline starter mix · \(lines.count) songs"
        )
        targetContext.insert(playlist)

        let existingTracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        var linkedCount = 0

        for (index, parsed) in lines.enumerated() {
            if let matched = Self.findBestMatch(title: parsed.title, artist: parsed.artist, in: existingTracks) {
                let entry = LocalPlaylistTrack(
                    musicItemID: matched.trackKey,
                    title: matched.title,
                    artistName: matched.artistName,
                    albumTitle: matched.albumTitle,
                    duration: matched.duration,
                    localAudioFileName: matched.fileName.isEmpty ? nil : matched.fileName,
                    localArtworkFileName: matched.artworkFileName,
                    sortOrder: index,
                    playlist: playlist
                )
                playlist.tracks.append(entry)
                if matched.isAudioAvailable {
                    linkedCount += 1
                }
            } else {
                let placeholder = OfflineTrack(
                    title: parsed.title,
                    artistName: parsed.artist,
                    fileName: "",
                    artworkFileName: nil
                )
                targetContext.insert(placeholder)
                let entry = LocalPlaylistTrack(
                    musicItemID: placeholder.trackKey,
                    title: placeholder.title,
                    artistName: placeholder.artistName,
                    sortOrder: index,
                    playlist: playlist
                )
                playlist.tracks.append(entry)
            }
        }

        try targetContext.save()
        return StarterPlaylistSummary(playlist: playlist, totalEntries: lines.count, linkedPlayableCount: linkedCount)
    }

    /// Seeds the user's personal starter playlists (`Hindi` and `Gods`) once on first launch
    /// so their favorite tracklists appear immediately and auto-link when matching files arrive.
    func seedFavoritePlaylistsIfNeeded(
        in context: ModelContext? = nil,
        defaults: UserDefaults = .standard
    ) {
        let seedKey = "toffee.didSeedStarterFavorites.v1"
        guard !defaults.bool(forKey: seedKey) else { return }

        let targetContext = context ?? PersistenceController.shared.mainContext
        let existingPlaylists = (try? targetContext.fetch(FetchDescriptor<LocalPlaylist>())) ?? []
        let existingNames = Set(existingPlaylists.map { $0.name.lowercased() })

        let starterMixes: [(name: String, tracks: String)] = [
            (
                name: "Hindi",
                tracks: """
                Saiyaara
                Wishes
                Bairan
                Barsaat - Banjaare
                Pal Pal
                Bandhu 2.0
                Mashooqa
                Jab Talak
                Udi Udi
                """
            ),
            (
                name: "Gods",
                tracks: """
                Kalabhairava Astana by Agam Agarwal
                Hanuman Chalisa Telugu by Hanuman Telugu
                Alakh Niranjan
                """
            ),
        ]

        for mix in starterMixes where !existingNames.contains(mix.name.lowercased()) {
            _ = try? createStarterPlaylist(named: mix.name, from: mix.tracks, in: targetContext)
        }

        defaults.set(true, forKey: seedKey)
    }

    struct BundledCuratedSpec {
        let sortOrder: Int
        let title: String
        let artist: String
        let legacyTitles: [String]
    }

    static func curatedMetadata(forBundledFileName fileName: String) -> BundledCuratedSpec? {
        let lower = fileName.lowercased()
        if lower.contains("saiyaara") || lower.contains("sayyara") {
            return BundledCuratedSpec(
                sortOrder: 0,
                title: "Saiyaara",
                artist: "Tanishk Bagchi, Faheem A, Arslan N",
                legacyTitles: ["sayyara", "saiyaara"]
            )
        }
        if lower.contains("wishes") {
            return BundledCuratedSpec(sortOrder: 1, title: "Wishes", artist: "Hindi Collection", legacyTitles: ["wishes"])
        }
        if lower.contains("bairan") || lower.contains("biran") {
            return BundledCuratedSpec(sortOrder: 2, title: "Bairan", artist: "Hindi Collection", legacyTitles: ["biran", "bairan"])
        }
        if lower.contains("barsaat") || lower.contains("barsat") {
            return BundledCuratedSpec(
                sortOrder: 3,
                title: "Barsaat - Banjaare",
                artist: "Hindi Collection",
                legacyTitles: ["barsat", "barsaat"]
            )
        }
        if lower.contains("pal pal") {
            return BundledCuratedSpec(sortOrder: 4, title: "Pal Pal", artist: "Afusic, Talwiinder", legacyTitles: ["pal pal"])
        }
        if lower.contains("bandhu") {
            return BundledCuratedSpec(
                sortOrder: 5,
                title: "Bandhu 2.0",
                artist: "Pritam, Kavita, Neeraj",
                legacyTitles: ["bandhu 2.0", "bandhu"]
            )
        }
        if lower.contains("mashooqa") {
            return BundledCuratedSpec(sortOrder: 6, title: "Mashooqa", artist: "Pritam", legacyTitles: ["mashooqa"])
        }
        if lower.contains("jab talak") || lower.contains("jab talk") {
            return BundledCuratedSpec(
                sortOrder: 7,
                title: "Jab Talak",
                artist: "Pritam, Arijit Singh, Akasa",
                legacyTitles: ["jab talks", "jab talak"]
            )
        }
        if lower.contains("udi udi") {
            return BundledCuratedSpec(
                sortOrder: 8,
                title: "Udi Udi",
                artist: "Aneesh Poojari, SarkarMusic",
                legacyTitles: ["udi udi"]
            )
        }
        return nil
    }

    /// Copies the user's bundled `hindi-music` audio files into `Documents/OfflineMusic/` once,
    /// cleans up titles/artists, extracts embedded duration/artwork, and populates the `Hindi` playlist.
    func importBundledHindiCollectionIfNeeded(
        in context: ModelContext? = nil,
        defaults: UserDefaults = .standard
    ) async {
        let importKey = "toffee.didImportBundledHindi.v2"
        guard !defaults.bool(forKey: importKey) else { return }

        guard let bundledFolder = Bundle.main.resourceURL?.appendingPathComponent("hindi-music", isDirectory: true),
              fileManager.fileExists(atPath: bundledFolder.path),
              let files = try? fileManager.contentsOfDirectory(
                  at: bundledFolder,
                  includingPropertiesForKeys: nil,
                  options: [.skipsHiddenFiles]
              ) else {
            return
        }

        let targetContext = context ?? PersistenceController.shared.mainContext
        try? ensureDirectories()

        let existingTracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        var importedPairs: [(order: Int, track: OfflineTrack)] = []

        for fileURL in files {
            let ext = fileURL.pathExtension.lowercased()
            guard Self.supportedExtensions.contains(ext) else { continue }
            guard let spec = Self.curatedMetadata(forBundledFileName: fileURL.lastPathComponent) else { continue }

            // Refresh existing tracks in context so already-imported songs aren't copied again.
            let currentTracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? existingTracks
            if let existingPlayable = currentTracks.first(where: {
                $0.isAudioAvailable && Self.normalize($0.title) == Self.normalize(spec.title)
            }) {
                importedPairs.append((spec.sortOrder, existingPlayable))
                continue
            }

            let stem = sanitizeFileStem(spec.title)
            let destFileName = currentTracks.first(where: { $0.fileName == fileURL.lastPathComponent })?.fileName
                ?? "\(stem).\(ext)"
            let destURL = Self.audioFileURL(for: destFileName)

            if !fileManager.fileExists(atPath: destURL.path) {
                try? fileManager.copyItem(at: fileURL, to: destURL)
            }

            let extracted = await extractMetadata(from: destURL)
            var artworkFileName: String?
            if let artData = extracted.artworkJPEGData {
                let artName = "offline-art-\(UUID().uuidString).jpg"
                try? artData.write(to: Self.artworkFileURL(for: artName), options: .atomic)
                artworkFileName = artName
            }

            let resolvedArtist = (extracted.artist != "Offline Library" && !extracted.artist.isEmpty)
                ? extracted.artist
                : spec.artist

            if let placeholder = currentTracks.first(where: { track in
                spec.legacyTitles.contains(where: { track.title.lowercased().contains($0) })
            }) {
                placeholder.title = spec.title
                placeholder.artistName = resolvedArtist
                placeholder.albumTitle = extracted.album ?? "Hindi Collection"
                placeholder.duration = extracted.duration
                placeholder.fileName = destFileName
                placeholder.artworkFileName = artworkFileName ?? placeholder.artworkFileName
                try? linkPlaylistEntries(for: placeholder, in: targetContext)
                importedPairs.append((spec.sortOrder, placeholder))
            } else {
                let track = OfflineTrack(
                    title: spec.title,
                    artistName: resolvedArtist,
                    albumTitle: extracted.album ?? "Hindi Collection",
                    duration: extracted.duration,
                    fileName: destFileName,
                    artworkFileName: artworkFileName
                )
                targetContext.insert(track)
                importedPairs.append((spec.sortOrder, track))
            }
        }

        guard !importedPairs.isEmpty else { return }

        let playlists = (try? targetContext.fetch(FetchDescriptor<LocalPlaylist>())) ?? []
        let hindiPlaylist: LocalPlaylist
        if let existing = playlists.first(where: { $0.name.caseInsensitiveCompare("Hindi") == .orderedSame }) {
            hindiPlaylist = existing
        } else {
            hindiPlaylist = LocalPlaylist(name: "Hindi", summary: "Offline Hindi favorites")
            targetContext.insert(hindiPlaylist)
        }

        // Remove older unlinked placeholders inside Hindi and rebuild in curated order
        for oldEntry in hindiPlaylist.tracks where oldEntry.localAudioFileName == nil {
            targetContext.delete(oldEntry)
        }
        hindiPlaylist.tracks.removeAll { $0.localAudioFileName == nil }

        let existingIDs = Set(hindiPlaylist.tracks.map(\.musicItemID))
        var nextOrder = (hindiPlaylist.tracks.map(\.sortOrder).max() ?? -1) + 1
        for pair in importedPairs.sorted(by: { $0.order < $1.order }) where !existingIDs.contains(pair.track.trackKey) {
            let entry = LocalPlaylistTrack(
                musicItemID: pair.track.trackKey,
                title: pair.track.title,
                artistName: pair.track.artistName,
                albumTitle: pair.track.albumTitle,
                duration: pair.track.duration,
                localAudioFileName: pair.track.fileName,
                localArtworkFileName: pair.track.artworkFileName,
                sortOrder: nextOrder,
                playlist: hindiPlaylist
            )
            hindiPlaylist.tracks.append(entry)
            nextOrder += 1
        }
        let godsIDs = Set(
            playlists
                .filter { $0.name.caseInsensitiveCompare("Gods") == .orderedSame }
                .flatMap { $0.tracks.map(\.musicItemID) }
        )
        let extraOfflineTracks = fetchPlayableTracks(in: targetContext)
            .filter { !godsIDs.contains($0.id) }
        _ = addAllAvailableSongs(to: hindiPlaylist, additionalTracks: extraOfflineTracks, in: targetContext)

        hindiPlaylist.summary = "Offline Hindi collection · \(hindiPlaylist.tracks.count) tracks"
        hindiPlaylist.updatedAt = .now

        try? targetContext.save()
        defaults.set(true, forKey: importKey)
    }

    /// Removes duplicate `OfflineTrack` records (same song imported multiple times or `-2`/`-3` copies)
    /// and duplicate `LocalPlaylistTrack` rows while keeping play history and clean files intact.
    func deduplicateOfflineTracks(in context: ModelContext? = nil) {
        let targetContext = context ?? PersistenceController.shared.mainContext
        let tracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        let playable = tracks.filter(\.isAudioAvailable)
        let grouped = Dictionary(grouping: playable) { track in
            Self.canonicalDeduplicationKey(for: track)
        }

        var remappedKeys: [String: OfflineTrack] = [:]
        var keeperArtworkFiles = Set<String>()
        var didMutate = false

        for (_, group) in grouped {
            guard group.count > 1 else {
                if let only = group.first, let art = only.artworkFileName {
                    keeperArtworkFiles.insert(art)
                }
                continue
            }

            let sorted = group.sorted { lhs, rhs in
                if lhs.playCount != rhs.playCount { return lhs.playCount > rhs.playCount }
                if lhs.fileName.count != rhs.fileName.count { return lhs.fileName.count < rhs.fileName.count }
                return lhs.addedAt < rhs.addedAt
            }

            let keeper = sorted[0]
            keeper.playCount = max(keeper.playCount, group.map(\.playCount).max() ?? 0)
            keeper.isFavourite = group.contains(where: \.isFavourite)
            if let art = keeper.artworkFileName ?? group.compactMap(\.artworkFileName).first {
                keeper.artworkFileName = art
                keeperArtworkFiles.insert(art)
            }

            for duplicate in sorted.dropFirst() {
                remappedKeys[duplicate.trackKey] = keeper
                if duplicate.fileName != keeper.fileName, !duplicate.fileName.isEmpty {
                    try? fileManager.removeItem(at: Self.audioFileURL(for: duplicate.fileName))
                }
                if let art = duplicate.artworkFileName, !keeperArtworkFiles.contains(art) {
                    try? fileManager.removeItem(at: Self.artworkFileURL(for: art))
                }
                targetContext.delete(duplicate)
                didMutate = true
            }
        }

        // Clean any playlist entries referencing removed duplicates or repeated by title inside the same playlist
        let playlists = (try? targetContext.fetch(FetchDescriptor<LocalPlaylist>())) ?? []
        let allLiveKeys = Dictionary(uniqueKeysWithValues: playable.map { ($0.trackKey, $0) })

        for playlist in playlists {
            var seenKeys = Set<String>()
            var cleanedOrder: [LocalPlaylistTrack] = []
            for entry in playlist.sortedTracks {
                if let keeper = remappedKeys[entry.musicItemID] ?? allLiveKeys[entry.musicItemID] {
                    if entry.musicItemID != keeper.trackKey
                        || entry.title != keeper.title
                        || entry.localArtworkFileName != keeper.artworkFileName {
                        entry.musicItemID = keeper.trackKey
                        entry.title = keeper.title
                        entry.artistName = keeper.artistName
                        entry.albumTitle = keeper.albumTitle
                        entry.duration = keeper.duration
                        entry.localAudioFileName = keeper.fileName
                        entry.localArtworkFileName = keeper.artworkFileName
                        didMutate = true
                    }
                }
                let entryDedupKey = Self.canonicalEntryKey(title: entry.title, fileName: entry.localAudioFileName)
                if seenKeys.insert(entryDedupKey).inserted {
                    cleanedOrder.append(entry)
                } else {
                    playlist.tracks.removeAll { $0.id == entry.id }
                    targetContext.delete(entry)
                    didMutate = true
                }
            }
            for (index, item) in cleanedOrder.enumerated() {
                item.sortOrder = index
            }
        }

        if didMutate {
            try? targetContext.save()
        }
    }

    // MARK: - Movie & Album Cover Art Lookup

    private struct ITunesSearchPayload: Decodable {
        struct Item: Decodable {
            let artworkUrl100: String?
        }
        let results: [Item]
    }

    /// Fetches official movie/single artwork via Apple's public iTunes Search API for any track
    /// missing local cover art and caches it inside `Documents/OfflineMusicArtwork/`.
    @discardableResult
    func fetchMissingCoverArtworkIfNeeded(
        in context: ModelContext? = nil,
        forceRetry: Bool = false
    ) async -> Int {
        let targetContext = context ?? PersistenceController.shared.mainContext
        try? ensureDirectories()

        let tracks = (try? targetContext.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        let missing = tracks.filter { track in
            if let art = track.artworkFileName,
               fileManager.fileExists(atPath: Self.artworkFileURL(for: art).path) {
                return false
            }
            return true
        }
        guard !missing.isEmpty else { return 0 }

        var updatedCount = 0
        let attemptedKey = "toffee.attemptedArtworkIDs.v1"
        var attempted = Set(UserDefaults.standard.stringArray(forKey: attemptedKey) ?? [])

        for track in missing {
            if !forceRetry && attempted.contains(track.trackKey) {
                continue
            }
            attempted.insert(track.trackKey)

            let queryCandidates = Self.artworkSearchQueries(for: track)
            var foundData: Data?
            for query in queryCandidates {
                if let data = await downloadITunesCoverJPEG(query: query) {
                    foundData = data
                    break
                }
            }

            guard let artData = foundData else { continue }
            let artName = "offline-art-\(UUID().uuidString).jpg"
            let artURL = Self.artworkFileURL(for: artName)
            do {
                try artData.write(to: artURL, options: .atomic)
                track.artworkFileName = artName
                try? linkPlaylistEntries(for: track, in: targetContext)
                updatedCount += 1
            } catch {
                continue
            }
        }

        UserDefaults.standard.set(Array(attempted), forKey: attemptedKey)
        if updatedCount > 0 {
            try? targetContext.save()
        }
        return updatedCount
    }

    private func downloadITunesCoverJPEG(query: String) async -> Data? {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        let urls = [
            "https://itunes.apple.com/search?term=\(encoded)&country=IN&media=music&entity=song&limit=3",
            "https://itunes.apple.com/search?term=\(encoded)&country=US&media=music&entity=song&limit=3",
        ]

        for raw in urls {
            guard let url = URL(string: raw) else { continue }
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let decoded = try? JSONDecoder().decode(ITunesSearchPayload.self, from: data),
                  let art100 = decoded.results.compactMap(\.artworkUrl100).first else {
                continue
            }
            let art600 = art100
                .replacingOccurrences(of: "100x100bb", with: "600x600bb")
                .replacingOccurrences(of: "100x100", with: "600x600")
            guard let imageURL = URL(string: art600),
                  let (imgData, imgResp) = try? await URLSession.shared.data(from: imageURL),
                  let imgHttp = imgResp as? HTTPURLResponse, (200..<300).contains(imgHttp.statusCode),
                  let image = UIImage(data: imgData) else {
                continue
            }
            return ImageDownsampler.jpegData(from: image, maxDimension: 640, quality: 0.86)
        }
        return nil
    }

    private static func artworkSearchQueries(for track: OfflineTrack) -> [String] {
        let lowerTitle = track.title.lowercased()
        var queries: [String] = []
        if lowerTitle.contains("saiyaara") {
            queries.append("Saiyaara Tanishk Bagchi Faheem")
            queries.append("Saiyaara Title Song")
        } else if lowerTitle.contains("bandhu") {
            queries.append("Bandhu 2.0 Cocktail 2 Pritam")
            queries.append("Bandhu 2.0 Pritam")
        } else if lowerTitle.contains("mashooqa") {
            queries.append("Mashooqa Cocktail 2 Pritam")
            queries.append("Mashooqa Pritam")
        } else if lowerTitle.contains("jab talak") {
            queries.append("Jab Talak Cocktail 2 Pritam Arijit")
            queries.append("Jab Talak Arijit Singh")
        } else if lowerTitle.contains("pal pal") {
            queries.append("Pal Pal Afusic Talwiinder")
        } else if lowerTitle.contains("barsaat") {
            queries.append("Barsaat Banjaare")
        } else if lowerTitle.contains("bairan") {
            queries.append("Bairan Banjaare")
        } else if lowerTitle.contains("wishes") {
            queries.append("Wishes Hasan Raheem Talwiinder")
        } else if lowerTitle.contains("kalabhairava") {
            queries.append("Kalabhairava Ashtakam Agam Aggarwal")
        } else if lowerTitle.contains("hanuman chalisa") {
            queries.append("Hanuman Chalisa HanuMan Telugu")
        }

        let cleanArtist = (track.artistName == "Personal Collection" || track.artistName == "Offline Library" || track.artistName == "Hindi Collection")
            ? ""
            : track.artistName
        if !cleanArtist.isEmpty {
            queries.append("\(track.title) \(cleanArtist)")
        }
        queries.append(track.title)
        return queries
    }

    private static func canonicalDeduplicationKey(for track: OfflineTrack) -> String {
        if let curated = curatedMetadata(forBundledFileName: track.fileName)
            ?? curatedMetadata(forBundledFileName: track.title) {
            return "curated:\(curated.sortOrder)"
        }
        let durBucket = Int(track.duration.rounded())
        return "track:\(normalize(track.title))|\(durBucket)"
    }

    private static func canonicalEntryKey(title: String, fileName: String?) -> String {
        if let fileName, let curated = curatedMetadata(forBundledFileName: fileName) {
            return "curated:\(curated.sortOrder)"
        }
        if let curated = curatedMetadata(forBundledFileName: title) {
            return "curated:\(curated.sortOrder)"
        }
        return "title:\(normalize(title))"
    }

    /// Adds all playable offline tracks (plus authorized local iPhone MediaLibrary tracks when available)
    /// into the given `LocalPlaylist`, skipping any tracks already present.
    @discardableResult
    func addAllAvailableSongs(
        to playlist: LocalPlaylist,
        additionalTracks: [TrackItem] = [],
        in context: ModelContext? = nil
    ) -> Int {
        let targetContext = context ?? PersistenceController.shared.mainContext
        let offline = fetchPlayableTracks(in: targetContext)
        let combined = offline + additionalTracks

        var existingIDs = Set(playlist.tracks.map(\.musicItemID))
        var existingTitles = Set(playlist.tracks.map { Self.normalize($0.title) })
        var nextOrder = (playlist.tracks.map(\.sortOrder).max() ?? -1) + 1
        var addedCount = 0

        for track in combined {
            let normTitle = Self.normalize(track.title)
            guard !existingIDs.contains(track.id), !existingTitles.contains(normTitle) else {
                continue
            }
            existingIDs.insert(track.id)
            existingTitles.insert(normTitle)

            let entry = LocalPlaylistTrack(
                musicItemID: track.id,
                title: track.title,
                artistName: track.artistName,
                albumTitle: track.albumTitle,
                duration: track.duration,
                localAudioFileName: track.localAudioFileName,
                localArtworkFileName: track.localArtworkFileName,
                sortOrder: nextOrder,
                playlist: playlist
            )
            playlist.tracks.append(entry)
            nextOrder += 1
            addedCount += 1
        }

        if addedCount > 0 {
            playlist.updatedAt = .now
            try? targetContext.save()
        }
        return addedCount
    }

    /// Directly attaches a picked local audio file to a specific placeholder `OfflineTrack`
    /// and updates matching playlist entries so it plays immediately.
    func linkAudioFile(
        from pickedURL: URL,
        toTrackKey trackKey: String,
        in context: ModelContext? = nil
    ) async throws -> OfflineTrack {
        let targetContext = context ?? PersistenceController.shared.mainContext
        try ensureDirectories()

        let scoped = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                pickedURL.stopAccessingSecurityScopedResource()
            }
        }

        let ext = pickedURL.pathExtension.lowercased()
        guard Self.supportedExtensions.contains(ext) else {
            throw OfflineMusicError.unsupportedAudioFormat
        }

        let stem = sanitizeFileStem(pickedURL.deletingPathExtension().lastPathComponent)
        let destFileName = uniqueFileName(stem: stem, ext: ext)
        let destURL = Self.audioFileURL(for: destFileName)
        try fileManager.copyItem(at: pickedURL, to: destURL)

        let extracted = await extractMetadata(from: destURL)
        var artworkFileName: String?
        if let artData = extracted.artworkJPEGData {
            let artName = "offline-art-\(UUID().uuidString).jpg"
            try? artData.write(to: Self.artworkFileURL(for: artName), options: .atomic)
            artworkFileName = artName
        }

        let descriptor = FetchDescriptor<OfflineTrack>(predicate: #Predicate { $0.trackKey == trackKey })
        if let target = try? targetContext.fetch(descriptor).first {
            if !target.fileName.isEmpty {
                try? fileManager.removeItem(at: Self.audioFileURL(for: target.fileName))
            }
            target.fileName = destFileName
            target.duration = extracted.duration
            target.albumTitle = extracted.album ?? target.albumTitle
            if target.artistName == "Personal Collection" && !extracted.artist.isEmpty && extracted.artist != "Offline Library" {
                target.artistName = extracted.artist
            }
            target.artworkFileName = artworkFileName ?? target.artworkFileName
            try? linkPlaylistEntries(for: target, in: targetContext)
            try targetContext.save()
            return target
        }

        let newTrack = OfflineTrack(
            trackKey: trackKey,
            title: extracted.title,
            artistName: extracted.artist,
            albumTitle: extracted.album,
            duration: extracted.duration,
            fileName: destFileName,
            artworkFileName: artworkFileName
        )
        targetContext.insert(newTrack)
        try? linkPlaylistEntries(for: newTrack, in: targetContext)
        try targetContext.save()
        return newTrack
    }

    static func parseTrackLines(from rawText: String) -> [(title: String, artist: String)] {
        rawText
            .components(separatedBy: .newlines)
            .compactMap { rawLine in
                var trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                // Strip leading bullets or list numbers like "1. " or "2) " or "- "
                trimmed = trimmed.replacingOccurrences(
                    of: #"^(\d+[\.\)\:]\s+|[-•*]\s+)"#,
                    with: "",
                    options: .regularExpression
                ).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }

                if let range = trimmed.range(of: " - ") ?? trimmed.range(of: " — ") ?? trimmed.range(of: " – ") {
                    let left = String(trimmed[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let right = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !left.isEmpty && !right.isEmpty {
                        return (title: right, artist: left)
                    }
                }

                if let byRange = trimmed.range(of: " by ", options: [.caseInsensitive, .backwards]) {
                    let title = String(trimmed[..<byRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let artist = String(trimmed[byRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !title.isEmpty && !artist.isEmpty {
                        return (title: title, artist: artist)
                    }
                }

                return (title: trimmed, artist: "Personal Collection")
            }
    }

    // MARK: - Playback Stats & Mutations

    func markPlayed(trackID: String, in context: ModelContext? = nil) {
        guard trackID.hasPrefix("offline:") else { return }
        let targetContext = context ?? PersistenceController.shared.mainContext
        let descriptor = FetchDescriptor<OfflineTrack>(predicate: #Predicate { $0.trackKey == trackID })
        if let track = try? targetContext.fetch(descriptor).first {
            track.lastPlayedAt = .now
            track.playCount += 1
            try? targetContext.save()
        }
    }

    func toggleFavourite(trackID: String, in context: ModelContext? = nil) -> Bool {
        guard trackID.hasPrefix("offline:") else { return false }
        let targetContext = context ?? PersistenceController.shared.mainContext
        let descriptor = FetchDescriptor<OfflineTrack>(predicate: #Predicate { $0.trackKey == trackID })
        if let track = try? targetContext.fetch(descriptor).first {
            track.isFavourite.toggle()
            try? targetContext.save()
            return track.isFavourite
        }
        return false
    }

    func deleteOfflineTrack(_ track: OfflineTrack, in context: ModelContext? = nil) {
        let targetContext = context ?? PersistenceController.shared.mainContext
        if !track.fileName.isEmpty {
            try? fileManager.removeItem(at: Self.audioFileURL(for: track.fileName))
        }
        if let art = track.artworkFileName {
            try? fileManager.removeItem(at: Self.artworkFileURL(for: art))
        }
        targetContext.delete(track)
        try? targetContext.save()
    }

    // MARK: - Library Queries

    func fetchAllOfflineTracks(in context: ModelContext? = nil) -> [OfflineTrack] {
        let targetContext = context ?? PersistenceController.shared.mainContext
        let descriptor = FetchDescriptor<OfflineTrack>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        return (try? targetContext.fetch(descriptor)) ?? []
    }

    func fetchPlayableTracks(in context: ModelContext? = nil) -> [TrackItem] {
        fetchAllOfflineTracks(in: context)
            .filter(\.isAudioAvailable)
            .map { $0.toTrackItem() }
    }

    func fetchRecentlyPlayed(limit: Int = 20, in context: ModelContext? = nil) -> [TrackItem] {
        fetchAllOfflineTracks(in: context)
            .filter { $0.isAudioAvailable && $0.lastPlayedAt != nil }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            .prefix(limit)
            .map { $0.toTrackItem() }
    }

    func fetchRecentlyAddedAlbums(limit: Int = 20, in context: ModelContext? = nil) -> [AlbumItem] {
        let tracks = fetchAllOfflineTracks(in: context).filter(\.isAudioAvailable)
        let grouped = Dictionary(grouping: tracks) { track in
            let albumName = (track.albumTitle?.isEmpty == false) ? track.albumTitle! : track.title
            return "\(albumName.lowercased())|\(track.artistName.lowercased())"
        }

        let albums = grouped.compactMap { (key, group) -> (AlbumItem, Date)? in
            guard let newest = group.max(by: { $0.addedAt < $1.addedAt }) else { return nil }
            let albumTitle = (newest.albumTitle?.isEmpty == false) ? newest.albumTitle! : newest.title
            let artFile = group.compactMap(\.artworkFileName).first
            let item = AlbumItem(
                id: "offline-album:\(key)",
                title: albumTitle,
                artistName: newest.artistName,
                trackCount: group.count,
                releaseDate: newest.addedAt,
                artwork: nil,
                localArtworkFileName: artFile
            )
            return (item, newest.addedAt)
        }

        return albums
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }

    func fetchLibraryAlbums(limit: Int = 120, in context: ModelContext? = nil) -> [AlbumItem] {
        fetchRecentlyAddedAlbums(limit: limit, in: context)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func fetchLibraryArtists(limit: Int = 120, in context: ModelContext? = nil) -> [ArtistItem] {
        let tracks = fetchAllOfflineTracks(in: context).filter(\.isAudioAvailable)
        let grouped = Dictionary(grouping: tracks) { $0.artistName }
        return grouped.map { artistName, group in
            ArtistItem(
                id: "offline-artist:\(artistName.lowercased())",
                name: artistName,
                artwork: nil,
                localArtworkFileName: group.compactMap(\.artworkFileName).first
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        .prefix(limit)
        .map { $0 }
    }

    func fetchTracks(for album: AlbumItem, in context: ModelContext? = nil) -> [TrackItem] {
        let tracks = fetchAllOfflineTracks(in: context).filter(\.isAudioAvailable)
        return tracks.filter { track in
            let candidateAlbum = (track.albumTitle?.isEmpty == false) ? track.albumTitle! : track.title
            return candidateAlbum.caseInsensitiveCompare(album.title) == .orderedSame
                && track.artistName.caseInsensitiveCompare(album.artistName) == .orderedSame
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        .map { $0.toTrackItem() }
    }

    func fetchDetail(for artist: ArtistItem, in context: ModelContext? = nil) -> ArtistDetailResult {
        let songs = fetchAllOfflineTracks(in: context)
            .filter { $0.isAudioAvailable && $0.artistName.caseInsensitiveCompare(artist.name) == .orderedSame }
            .sorted { $0.playCount > $1.playCount }
            .map { $0.toTrackItem() }
        let albums = fetchLibraryAlbums(limit: 200, in: context)
            .filter { $0.artistName.caseInsensitiveCompare(artist.name) == .orderedSame }
        return ArtistDetailResult(popularTracks: songs, albums: albums)
    }

    func search(query: String, limit: Int, in context: ModelContext? = nil) -> SearchResultsBundle {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let targetContext = context ?? PersistenceController.shared.mainContext
        let tracks = fetchPlayableTracks(in: targetContext)
            .filter {
                $0.title.localizedCaseInsensitiveContains(trimmed)
                    || $0.artistName.localizedCaseInsensitiveContains(trimmed)
                    || ($0.albumTitle?.localizedCaseInsensitiveContains(trimmed) ?? false)
            }
        let albums = fetchLibraryAlbums(limit: 200, in: targetContext)
            .filter {
                $0.title.localizedCaseInsensitiveContains(trimmed)
                    || $0.artistName.localizedCaseInsensitiveContains(trimmed)
            }
        let artists = fetchLibraryArtists(limit: 200, in: targetContext)
            .filter { $0.name.localizedCaseInsensitiveContains(trimmed) }

        let localPlaylists = ((try? targetContext.fetch(FetchDescriptor<LocalPlaylist>())) ?? [])
            .filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            .prefix(limit)
            .map { playlist in
                PlaylistItem(
                    id: playlist.id.uuidString,
                    name: playlist.name,
                    descriptionText: playlist.summary,
                    source: .localCustom,
                    isEditable: true
                )
            }

        return SearchResultsBundle(
            songs: Array(tracks.prefix(limit)),
            albums: Array(albums.prefix(limit)),
            artists: Array(artists.prefix(limit)),
            playlists: Array(localPlaylists)
        )
    }

    // MARK: - Private Audio File Ingestion & Matching

    private func ingestAudioFile(
        from sourceURL: URL,
        moveOriginal: Bool,
        sourceURLString: String?,
        in context: ModelContext
    ) async throws -> OfflineTrack {
        let ext = sourceURL.pathExtension.lowercased()
        let stem = sanitizeFileStem(sourceURL.deletingPathExtension().lastPathComponent)
        let destFileName = uniqueFileName(stem: stem, ext: ext.isEmpty ? "mp3" : ext)
        let destURL = Self.audioFileURL(for: destFileName)

        if moveOriginal {
            try fileManager.moveItem(at: sourceURL, to: destURL)
        } else {
            try fileManager.copyItem(at: sourceURL, to: destURL)
        }

        return try await registerExistingStoredFile(
            at: destURL,
            sourceURLString: sourceURLString,
            in: context
        )
    }

    private func registerExistingStoredFile(
        at storedURL: URL,
        overrideTitle: String? = nil,
        overrideArtist: String? = nil,
        sourceURLString: String? = nil,
        in context: ModelContext
    ) async throws -> OfflineTrack {
        let extracted = await extractMetadata(from: storedURL)
        let fileName = storedURL.lastPathComponent
        let finalTitle = overrideTitle ?? extracted.title
        let finalArtist = overrideArtist ?? extracted.artist

        var artworkFileName: String?
        if let artData = extracted.artworkJPEGData {
            let artName = "offline-art-\(UUID().uuidString).jpg"
            let artURL = Self.artworkFileURL(for: artName)
            try? artData.write(to: artURL, options: .atomic)
            artworkFileName = artName
        }

        // Check if any unlinked starter/wishlist track matches this imported file
        let existingAll = (try? context.fetch(FetchDescriptor<OfflineTrack>())) ?? []
        if let placeholder = existingAll.first(where: {
            !$0.isAudioAvailable && Self.titlesLikelyMatch($0.title, finalTitle, candidateFilename: fileName)
        }) {
            placeholder.fileName = fileName
            placeholder.title = finalTitle
            if placeholder.artistName == "Personal Collection" || !finalArtist.isEmpty {
                placeholder.artistName = finalArtist
            }
            placeholder.albumTitle = extracted.album ?? placeholder.albumTitle
            placeholder.duration = extracted.duration
            placeholder.artworkFileName = artworkFileName ?? placeholder.artworkFileName
            placeholder.sourceURLString = sourceURLString ?? placeholder.sourceURLString
            try? linkPlaylistEntries(for: placeholder, in: context)
            try context.save()
            return placeholder
        }

        let track = OfflineTrack(
            title: finalTitle,
            artistName: finalArtist,
            albumTitle: extracted.album,
            duration: extracted.duration,
            fileName: fileName,
            artworkFileName: artworkFileName,
            sourceURLString: sourceURLString
        )
        context.insert(track)
        try context.save()
        return track
    }

    private func linkPlaylistEntries(for track: OfflineTrack, in context: ModelContext) throws {
        let key = track.trackKey
        let descriptor = FetchDescriptor<LocalPlaylistTrack>(predicate: #Predicate { $0.musicItemID == key })
        let entries = try context.fetch(descriptor)
        for entry in entries {
            entry.title = track.title
            entry.artistName = track.artistName
            entry.albumTitle = track.albumTitle
            entry.duration = track.duration
            entry.localAudioFileName = track.fileName
            entry.localArtworkFileName = track.artworkFileName
        }
    }

    private func extractMetadata(from fileURL: URL) async -> (
        title: String,
        artist: String,
        album: String?,
        duration: TimeInterval,
        artworkJPEGData: Data?
    ) {
        let fallback = parseArtistAndTitle(fromFilename: fileURL.deletingPathExtension().lastPathComponent)
        let asset = AVURLAsset(url: fileURL)

        var durationSeconds: TimeInterval = 0
        if let rawDuration = try? await asset.load(.duration),
           rawDuration.seconds.isFinite,
           rawDuration.seconds > 0 {
            durationSeconds = rawDuration.seconds
        }

        let items = (try? await asset.load(.commonMetadata)) ?? []
        var title: String?
        var artist: String?
        var album: String?
        var artworkData: Data?

        for item in items {
            switch item.commonKey {
            case .commonKeyTitle:
                if title == nil {
                    title = (try? await item.load(.stringValue))?.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            case .commonKeyArtist:
                if artist == nil {
                    artist = (try? await item.load(.stringValue))?.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            case .commonKeyAlbumName:
                if album == nil {
                    album = (try? await item.load(.stringValue))?.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            case .commonKeyArtwork:
                if artworkData == nil,
                   let raw = try? await item.load(.dataValue),
                   let image = UIImage(data: raw) {
                    artworkData = ImageDownsampler.jpegData(from: image, maxDimension: 640, quality: 0.86)
                }
            default:
                break
            }
        }

        let resolvedTitle = (title?.isEmpty == false ? title! : fallback.title)
        let resolvedArtist = (artist?.isEmpty == false ? artist! : fallback.artist)
        let resolvedAlbum = (album?.isEmpty == false ? album : nil)
        return (resolvedTitle, resolvedArtist, resolvedAlbum, durationSeconds, artworkData)
    }

    private func parseArtistAndTitle(fromFilename raw: String) -> (title: String, artist: String) {
        let cleaned = raw
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = cleaned.range(of: " - ") {
            let artist = String(cleaned[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let title = String(cleaned[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !artist.isEmpty && !title.isEmpty {
                return (title, artist)
            }
        }
        return (cleaned.isEmpty ? "Untitled Track" : cleaned, "Offline Library")
    }

    private func inferAudioExtension(mimeType: String, urlExt: String, suggestedExt: String) -> String? {
        if Self.supportedExtensions.contains(urlExt) { return urlExt }
        if Self.supportedExtensions.contains(suggestedExt) { return suggestedExt }
        if mimeType.contains("mpeg") || mimeType.contains("mp3") { return "mp3" }
        if mimeType.contains("mp4") || mimeType.contains("m4a") || mimeType.contains("aac") { return "m4a" }
        if mimeType.contains("flac") { return "flac" }
        if mimeType.contains("wav") || mimeType.contains("wave") { return "wav" }
        if mimeType.contains("aiff") { return "aiff" }
        if mimeType.hasPrefix("audio/") { return "mp3" }
        return nil
    }

    private func sanitizeFileStem(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = raw.unicodeScalars
            .map { invalid.contains($0) ? "-" : Character($0) }
            .reduce(into: "") { $0.append($1) }
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "track" : cleaned
    }

    private func uniqueFileName(stem: String, ext: String) -> String {
        var candidate = "\(stem).\(ext)"
        var counter = 2
        while fileManager.fileExists(atPath: Self.audioFileURL(for: candidate).path) {
            candidate = "\(stem)-\(counter).\(ext)"
            counter += 1
        }
        return candidate
    }

    private static func findBestMatch(title: String, artist: String, in tracks: [OfflineTrack]) -> OfflineTrack? {
        let normalizedTitle = normalize(title)
        let normalizedArtist = normalize(artist)
        return tracks.first { track in
            let trackTitle = normalize(track.title)
            let trackFile = normalize((track.fileName as NSString).deletingPathExtension)
            let titleMatches = trackTitle == normalizedTitle
                || trackTitle.contains(normalizedTitle)
                || trackFile.contains(normalizedTitle)
            if !titleMatches { return false }
            if normalizedArtist == "personal collection" || normalizedArtist.isEmpty {
                return true
            }
            return normalize(track.artistName).contains(normalizedArtist) || trackFile.contains(normalizedArtist)
        }
    }

    private static func titlesLikelyMatch(_ placeholderTitle: String, _ importedTitle: String, candidateFilename: String) -> Bool {
        let a = normalize(placeholderTitle)
        let b = normalize(importedTitle)
        let f = normalize((candidateFilename as NSString).deletingPathExtension)
        guard !a.isEmpty else { return false }
        return a == b || b.contains(a) || a.contains(b) || f.contains(a)
    }

    private static func normalize(_ value: String) -> String {
        value.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

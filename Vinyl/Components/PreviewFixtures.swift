#if DEBUG
import Foundation
import Observation

/// Sample fixtures and in-memory preview services strictly scoped to `#if DEBUG`
/// for SwiftUI Xcode Canvas `#Preview` blocks. Never used in production builds.
enum PreviewFixtures {
    static let tracks: [TrackItem] = [
        TrackItem(
            id: "preview-track-1",
            title: "Says",
            artistName: "Nils Frahm",
            albumTitle: "Spaces",
            duration: 500,
            isPlayable: true
        ),
        TrackItem(
            id: "preview-track-2",
            title: "Blue in Green",
            artistName: "Miles Davis",
            albumTitle: "Kind of Blue",
            duration: 327,
            isPlayable: true
        ),
        TrackItem(
            id: "preview-track-3",
            title: "Avril 14th",
            artistName: "Aphex Twin",
            albumTitle: "Drukqs",
            duration: 125,
            isPlayable: true
        ),
        TrackItem(
            id: "preview-track-4",
            title: "Experience",
            artistName: "Ludovico Einaudi",
            albumTitle: "In a Time Lapse",
            duration: 315,
            isPlayable: true
        ),
        TrackItem(
            id: "preview-track-5",
            title: "Nuvole Bianche",
            artistName: "Ludovico Einaudi",
            albumTitle: "Una Mattina",
            duration: 357,
            isPlayable: true
        ),
    ]

    static let albums: [AlbumItem] = [
        AlbumItem(
            id: "preview-album-1",
            title: "Spaces",
            artistName: "Nils Frahm",
            trackCount: 10,
            releaseDate: Date(timeIntervalSince1970: 1_384_819_200)
        ),
        AlbumItem(
            id: "preview-album-2",
            title: "Kind of Blue",
            artistName: "Miles Davis",
            trackCount: 5,
            releaseDate: Date(timeIntervalSince1970: -327_456_000)
        ),
        AlbumItem(
            id: "preview-album-3",
            title: "Drukqs",
            artistName: "Aphex Twin",
            trackCount: 30,
            releaseDate: Date(timeIntervalSince1970: 1_003_708_800)
        ),
        AlbumItem(
            id: "preview-album-4",
            title: "In a Time Lapse",
            artistName: "Ludovico Einaudi",
            trackCount: 14,
            releaseDate: Date(timeIntervalSince1970: 1_358_726_400)
        ),
    ]

    static let artists: [ArtistItem] = [
        ArtistItem(id: "preview-artist-1", name: "Nils Frahm"),
        ArtistItem(id: "preview-artist-2", name: "Miles Davis"),
        ArtistItem(id: "preview-artist-3", name: "Aphex Twin"),
        ArtistItem(id: "preview-artist-4", name: "Ludovico Einaudi"),
    ]

    static let playlists: [PlaylistItem] = [
        PlaylistItem(
            id: "preview-pl-1",
            name: "Late Night Analog",
            descriptionText: "Warm piano, ambient synth, and quiet jazz.",
            source: .appleMusicLibrary,
            isEditable: false
        ),
        PlaylistItem(
            id: "preview-pl-2",
            name: "Sunday Morning Spin",
            descriptionText: "Slow acoustic records for coffee.",
            source: .appleMusicLibrary,
            isEditable: false
        ),
    ]

    static let activePlayback = PlaybackStateSnapshot(
        currentTrack: tracks[0],
        status: .playing,
        elapsedTime: 142,
        duration: 500,
        isShuffleEnabled: false,
        repeatMode: .off,
        queueCount: tracks.count,
        queueItems: tracks,
        currentQueueIndex: 0
    )
}

@MainActor
@Observable
final class PreviewAuthorizationService: AuthorizationServicing {
    var authorizationState: MusicAuthorizationState
    var subscriptionCapabilities: SubscriptionCapabilities

    init(
        authorizationState: MusicAuthorizationState = .authorized,
        subscriptionCapabilities: SubscriptionCapabilities = SubscriptionCapabilities(
            canPlayCatalogContent: true,
            hasCloudLibraryEnabled: true
        )
    ) {
        self.authorizationState = authorizationState
        self.subscriptionCapabilities = subscriptionCapabilities
    }

    func refreshStatus() async {}

    func requestAuthorization() async -> MusicAuthorizationState {
        authorizationState = .authorized
        return .authorized
    }
}

@MainActor
final class PreviewMusicService: MusicServicing {
    func fetchRecentlyPlayed() async throws -> [TrackItem] { PreviewFixtures.tracks }
    func fetchRecentlyAddedAlbums() async throws -> [AlbumItem] { PreviewFixtures.albums }
    func fetchLibrarySongs(limit: Int) async throws -> [TrackItem] { Array(PreviewFixtures.tracks.prefix(limit)) }
    func fetchLibraryAlbums(limit: Int) async throws -> [AlbumItem] { Array(PreviewFixtures.albums.prefix(limit)) }
    func fetchLibraryArtists(limit: Int) async throws -> [ArtistItem] { Array(PreviewFixtures.artists.prefix(limit)) }
    func fetchLibraryPlaylists(limit: Int) async throws -> [PlaylistItem] { Array(PreviewFixtures.playlists.prefix(limit)) }
    func fetchTracks(for album: AlbumItem) async throws -> [TrackItem] { PreviewFixtures.tracks }
    func fetchTracks(for playlist: PlaylistItem) async throws -> [TrackItem] { PreviewFixtures.tracks }

    func fetchDetail(for artist: ArtistItem) async throws -> ArtistDetailResult {
        let tracks = PreviewFixtures.tracks.filter { $0.artistName == artist.name }
        let albums = PreviewFixtures.albums.filter { $0.artistName == artist.name }
        return ArtistDetailResult(
            popularTracks: tracks.isEmpty ? PreviewFixtures.tracks : tracks,
            albums: albums.isEmpty ? PreviewFixtures.albums : albums
        )
    }

    func search(query: String, limit: Int) async throws -> SearchResultsBundle {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return .empty }
        return SearchResultsBundle(
            songs: PreviewFixtures.tracks.filter {
                $0.title.lowercased().contains(trimmed) || $0.artistName.lowercased().contains(trimmed)
            },
            albums: PreviewFixtures.albums.filter {
                $0.title.lowercased().contains(trimmed) || $0.artistName.lowercased().contains(trimmed)
            },
            artists: PreviewFixtures.artists.filter {
                $0.name.lowercased().contains(trimmed)
            },
            playlists: PreviewFixtures.playlists.filter {
                $0.name.lowercased().contains(trimmed)
            }
        )
    }
}

@MainActor
@Observable
final class PreviewPlaybackService: PlaybackServicing {
    var snapshot: PlaybackStateSnapshot
    private var queue: [TrackItem] = PreviewFixtures.tracks
    private var currentIndex: Int = 0

    init(snapshot: PlaybackStateSnapshot = PreviewFixtures.activePlayback) {
        self.snapshot = snapshot
        if !snapshot.queueItems.isEmpty {
            self.queue = snapshot.queueItems
            self.currentIndex = snapshot.currentQueueIndex ?? 0
        }
    }

    func play(track: TrackItem, in queue: [TrackItem]) async throws {
        self.queue = queue.isEmpty ? [track] : queue
        self.currentIndex = self.queue.firstIndex(where: { $0.id == track.id }) ?? 0
        syncQueueSnapshot(track: track, status: .playing, elapsed: 0)
    }

    func play(tracks: [TrackItem], startingAt index: Int) async throws {
        guard tracks.indices.contains(index) else { return }
        try await play(track: tracks[index], in: tracks)
    }

    func play(album: AlbumItem, startingAt trackIndex: Int) async throws {
        try await play(tracks: PreviewFixtures.tracks, startingAt: min(trackIndex, PreviewFixtures.tracks.count - 1))
    }

    func play(playlist: PlaylistItem, startingAt trackIndex: Int) async throws {
        try await play(tracks: PreviewFixtures.tracks, startingAt: min(trackIndex, PreviewFixtures.tracks.count - 1))
    }

    func togglePlayPause() async throws {
        snapshot.status = snapshot.isPlaying ? .paused : .playing
    }

    func pause() {
        snapshot.status = .paused
    }

    func skipToNext() async throws {
        guard !queue.isEmpty else { return }
        currentIndex = (currentIndex + 1) % queue.count
        syncQueueSnapshot(track: queue[currentIndex], status: .playing, elapsed: 0)
    }

    func skipToPrevious() async throws {
        guard !queue.isEmpty else { return }
        currentIndex = (currentIndex - 1 + queue.count) % queue.count
        syncQueueSnapshot(track: queue[currentIndex], status: .playing, elapsed: 0)
    }

    func seek(to time: TimeInterval) {
        snapshot.elapsedTime = min(max(0, time), snapshot.duration)
    }

    func toggleShuffle() {
        snapshot.isShuffleEnabled.toggle()
    }

    func cycleRepeatMode() {
        switch snapshot.repeatMode {
        case .off: snapshot.repeatMode = .all
        case .all: snapshot.repeatMode = .one
        case .one: snapshot.repeatMode = .off
        }
    }

    func enqueueNext(_ track: TrackItem) async throws {
        let insertIndex = min(currentIndex + 1, queue.count)
        queue.insert(track, at: insertIndex)
        syncQueueSnapshot(track: snapshot.currentTrack, status: snapshot.status, elapsed: snapshot.elapsedTime)
    }

    func enqueueLater(_ track: TrackItem) async throws {
        queue.append(track)
        syncQueueSnapshot(track: snapshot.currentTrack, status: snapshot.status, elapsed: snapshot.elapsedTime)
    }

    func playQueueItem(at index: Int) async throws {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        syncQueueSnapshot(track: queue[index], status: .playing, elapsed: 0)
    }

    func moveQueueItem(from source: IndexSet, to destination: Int) async throws {
        let activeID = snapshot.currentTrack?.id
        queue.move(fromOffsets: source, toOffset: destination)
        currentIndex = queue.firstIndex(where: { $0.id == activeID }) ?? 0
        syncQueueSnapshot(track: snapshot.currentTrack, status: snapshot.status, elapsed: snapshot.elapsedTime)
    }

    func removeQueueItems(at offsets: IndexSet) async throws {
        let activeID = snapshot.currentTrack?.id
        queue.remove(atOffsets: offsets)
        if queue.isEmpty {
            snapshot = .empty
            return
        }
        currentIndex = queue.firstIndex(where: { $0.id == activeID }) ?? 0
        syncQueueSnapshot(track: queue[currentIndex], status: snapshot.status, elapsed: snapshot.elapsedTime)
    }

    func clearUpNext() async throws {
        if let current = snapshot.currentTrack {
            queue = [current]
            currentIndex = 0
            syncQueueSnapshot(track: current, status: snapshot.status, elapsed: snapshot.elapsedTime)
        } else {
            queue = []
            snapshot = .empty
        }
    }

    private func syncQueueSnapshot(track: TrackItem?, status: PlaybackStatus, elapsed: TimeInterval) {
        snapshot.currentTrack = track
        snapshot.duration = track?.duration ?? 0
        snapshot.elapsedTime = elapsed
        snapshot.status = status
        snapshot.queueCount = queue.count
        snapshot.queueItems = queue
        snapshot.currentQueueIndex = queue.isEmpty ? nil : currentIndex
    }
}
#endif

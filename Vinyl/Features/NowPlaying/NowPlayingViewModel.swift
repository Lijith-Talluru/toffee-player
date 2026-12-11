import Foundation
import Observation

@MainActor
@Observable
final class NowPlayingViewModel {
    private let playbackService: any PlaybackServicing
    var errorMessage: String?

    init(playbackService: any PlaybackServicing) {
        self.playbackService = playbackService
    }

    var snapshot: PlaybackStateSnapshot {
        playbackService.snapshot
    }

    func togglePlayPause() {
        Task {
            do {
                try await playbackService.togglePlayPause()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func skipToNext() {
        Task {
            do {
                try await playbackService.skipToNext()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func skipToPrevious() {
        Task {
            do {
                try await playbackService.skipToPrevious()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func seek(to time: TimeInterval) {
        playbackService.seek(to: time)
    }

    func toggleShuffle() {
        playbackService.toggleShuffle()
    }

    func cycleRepeatMode() {
        playbackService.cycleRepeatMode()
    }

    func playQueueItem(at index: Int) {
        Task {
            do {
                try await playbackService.playQueueItem(at: index)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func moveQueueItem(from source: IndexSet, to destination: Int) {
        Task {
            do {
                try await playbackService.moveQueueItem(from: source, to: destination)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func removeQueueItems(at offsets: IndexSet) {
        Task {
            do {
                try await playbackService.removeQueueItems(at: offsets)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func clearUpNext() {
        Task {
            do {
                try await playbackService.clearUpNext()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

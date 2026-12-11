import Foundation

/// Pure formatting utilities for track durations and remaining time readouts.
enum TimeFormatting {
    static func formatDuration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let totalSeconds = Int(seconds.rounded(.down))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        } else {
            return String(format: "%d:%02d", minutes, secs)
        }
    }

    static func formatRemaining(_ remainingSeconds: TimeInterval) -> String {
        let formatted = formatDuration(max(0, remainingSeconds))
        return "-\(formatted)"
    }
}

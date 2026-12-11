import Foundation

/// Pure value-type state machine for smooth, zero-jump turntable platter rotation.
/// Computes the disc angle directly from timestamps so `TimelineView` never mutates
/// `@State` on every animation frame.
struct TurntableSpinState: Equatable, Sendable {
    var baseAngle: Double = 0
    var spinStartDate: Date?
    var isSpinning: Bool { spinStartDate != nil }

    /// Calm visual rotation (~14 seconds per 360° revolution).
    let degreesPerSecond: Double
    /// Duration of the smooth motor spin-up ramp when playback starts.
    let rampUpDuration: TimeInterval

    init(
        baseAngle: Double = 0,
        spinStartDate: Date? = nil,
        degreesPerSecond: Double = 360.0 / 14.0,
        rampUpDuration: TimeInterval = 0.45
    ) {
        self.baseAngle = baseAngle
        self.spinStartDate = spinStartDate
        self.degreesPerSecond = degreesPerSecond
        self.rampUpDuration = rampUpDuration
    }

    /// Starts spinning smoothly from `baseAngle` at `date`.
    mutating func beginSpin(at date: Date = .now) {
        guard spinStartDate == nil else { return }
        spinStartDate = date
    }

    /// Freezes rotation at the exact current angle so pausing never snaps visually.
    mutating func pauseSpin(at date: Date = .now) {
        guard spinStartDate != nil else { return }
        baseAngle = normalizedAngle(angle(at: date))
        spinStartDate = nil
    }

    /// Computes the platter angle in degrees at a given timestamp without mutating state.
    func angle(at date: Date) -> Double {
        guard let start = spinStartDate else {
            return baseAngle
        }
        let elapsed = max(0, date.timeIntervalSince(start))
        let displacement: Double

        if rampUpDuration > 0 && elapsed < rampUpDuration {
            // Smooth quadratic ease-in matching motor torque acceleration (continuous velocity at rampUpDuration).
            displacement = 0.5 * (degreesPerSecond / rampUpDuration) * elapsed * elapsed
        } else {
            let rampDistance = 0.5 * degreesPerSecond * rampUpDuration
            let steadyElapsed = max(0, elapsed - rampUpDuration)
            displacement = rampDistance + steadyElapsed * degreesPerSecond
        }

        return baseAngle + displacement
    }

    private func normalizedAngle(_ raw: Double) -> Double {
        let remainder = raw.truncatingRemainder(dividingBy: 360)
        return remainder >= 0 ? remainder : remainder + 360
    }
}

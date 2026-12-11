import XCTest
@testable import Vinyl

final class TurntableSpinStateTests: XCTestCase {
    func testSpinUpRampAndSteadyRotation() {
        let start = Date(timeIntervalSince1970: 1_000)
        var state = TurntableSpinState(
            baseAngle: 10,
            spinStartDate: nil,
            degreesPerSecond: 20,
            rampUpDuration: 0.5
        )

        XCTAssertEqual(state.angle(at: start), 10, accuracy: 0.0001)

        state.beginSpin(at: start)
        // End of ramp: 0.5 * 20 * 0.5 = 5.0 degrees displaced
        XCTAssertEqual(state.angle(at: start.addingTimeInterval(0.5)), 15.0, accuracy: 0.0001)
        // 1.0s after ramp: +20 degrees
        XCTAssertEqual(state.angle(at: start.addingTimeInterval(1.5)), 35.0, accuracy: 0.0001)
    }

    func testPauseAndResumePreservesExactAngle() {
        let t0 = Date(timeIntervalSince1970: 2_000)
        var state = TurntableSpinState(
            baseAngle: 0,
            spinStartDate: nil,
            degreesPerSecond: 30,
            rampUpDuration: 0
        )

        state.beginSpin(at: t0)
        state.pauseSpin(at: t0.addingTimeInterval(2.5)) // 75 degrees
        XCTAssertFalse(state.isSpinning)
        XCTAssertEqual(state.baseAngle, 75, accuracy: 0.0001)
        XCTAssertEqual(state.angle(at: t0.addingTimeInterval(10)), 75, accuracy: 0.0001)

        state.beginSpin(at: t0.addingTimeInterval(10))
        XCTAssertEqual(state.angle(at: t0.addingTimeInterval(11)), 105, accuracy: 0.0001)
    }

    func testPauseNormalizesBeyond360Degrees() {
        let t0 = Date(timeIntervalSince1970: 3_000)
        var state = TurntableSpinState(
            baseAngle: 350,
            spinStartDate: nil,
            degreesPerSecond: 20,
            rampUpDuration: 0
        )

        state.beginSpin(at: t0)
        state.pauseSpin(at: t0.addingTimeInterval(1.0)) // 370 -> 10
        XCTAssertEqual(state.baseAngle, 10, accuracy: 0.0001)
    }
}

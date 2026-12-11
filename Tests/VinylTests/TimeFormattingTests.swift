import XCTest
@testable import Vinyl

final class TimeFormattingTests: XCTestCase {
    func testFormatDurationMinutesAndSeconds() {
        XCTAssertEqual(TimeFormatting.formatDuration(0), "0:00")
        XCTAssertEqual(TimeFormatting.formatDuration(9), "0:09")
        XCTAssertEqual(TimeFormatting.formatDuration(65), "1:05")
        XCTAssertEqual(TimeFormatting.formatDuration(248), "4:08")
    }

    func testFormatDurationHours() {
        XCTAssertEqual(TimeFormatting.formatDuration(3661), "1:01:01")
    }

    func testFormatDurationHandlesInvalidNumbers() {
        XCTAssertEqual(TimeFormatting.formatDuration(-5), "0:00")
        XCTAssertEqual(TimeFormatting.formatDuration(.nan), "0:00")
        XCTAssertEqual(TimeFormatting.formatDuration(.infinity), "0:00")
    }

    func testFormatRemainingPrefixesMinus() {
        XCTAssertEqual(TimeFormatting.formatRemaining(125), "-2:05")
        XCTAssertEqual(TimeFormatting.formatRemaining(-10), "-0:00")
    }
}

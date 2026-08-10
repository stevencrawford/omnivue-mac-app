import XCTest
@testable import OmnivueStatusBarCore

final class QuietHoursTests: XCTestCase {
    private func date(hour: Int, minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: 2026, month: 8, day: 10, hour: hour, minute: minute))!
    }

    func testNormalWindow() {
        XCTAssertTrue(QuietHours.inQuietHours(start: "09:00", end: "17:00", now: date(hour: 12, minute: 0)))
        XCTAssertFalse(QuietHours.inQuietHours(start: "09:00", end: "17:00", now: date(hour: 8, minute: 59)))
        XCTAssertFalse(QuietHours.inQuietHours(start: "09:00", end: "17:00", now: date(hour: 17, minute: 0)))
    }

    func testOvernightWindow() {
        let window = "22:00", end = "08:00"
        XCTAssertTrue(QuietHours.inQuietHours(start: window, end: end, now: date(hour: 23, minute: 30)))
        XCTAssertTrue(QuietHours.inQuietHours(start: window, end: end, now: date(hour: 7, minute: 59)))
        XCTAssertFalse(QuietHours.inQuietHours(start: window, end: end, now: date(hour: 12, minute: 0)))
    }

    func testZeroLengthWindowIsNeverQuiet() {
        XCTAssertFalse(QuietHours.inQuietHours(start: "08:00", end: "08:00", now: date(hour: 8, minute: 0)))
    }

    func testInvalidTimesAreNeverQuiet() {
        XCTAssertFalse(QuietHours.inQuietHours(start: "25:00", end: "08:00", now: date(hour: 3, minute: 0)))
        XCTAssertFalse(QuietHours.inQuietHours(start: "08", end: "08:00", now: date(hour: 3, minute: 0)))
    }
}

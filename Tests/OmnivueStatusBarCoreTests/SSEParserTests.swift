import XCTest
@testable import OmnivueStatusBarCore

final class SSEParserTests: XCTestCase {
    func testParsesEventAndData() {
        let event = SSEParser.parse(lines: ["event: notification", "data: {\"id\":\"1\"}", ""])
        XCTAssertEqual(event?.name, "notification")
        XCTAssertEqual(event?.data, "{\"id\":\"1\"}")
    }

    func testParsesDataOnly() {
        let event = SSEParser.parse(lines: ["data: {}"])
        XCTAssertNil(event?.name)
        XCTAssertEqual(event?.data, "{}")
    }

    func testIgnoresCommentsAndUnknownFields() {
        let event = SSEParser.parse(lines: [": keepalive", "event: update", "id: 3", "data: {}"])
        XCTAssertEqual(event?.name, "update")
        XCTAssertEqual(event?.data, "{}")
    }

    func testMissingDataIsNotAnEvent() {
        XCTAssertNil(SSEParser.parse(lines: ["event: update"]))
    }
}

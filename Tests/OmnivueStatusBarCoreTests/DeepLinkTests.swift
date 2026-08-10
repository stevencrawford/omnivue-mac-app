import XCTest
@testable import OmnivueStatusBarCore

final class DeepLinkTests: XCTestCase {
    private let base = URL(string: "http://127.0.0.1:6275")!

    func testSessionDeepLink() throws {
        let url = try XCTUnwrap(DeepLink.sessionURL(baseURL: base, sessionID: "abc123"))
        XCTAssertEqual(url.absoluteString, "http://127.0.0.1:6275/#/session/abc123")
    }

    func testSessionDeepLinkEncodesSpecialCharacters() throws {
        let url = try XCTUnwrap(DeepLink.sessionURL(baseURL: base, sessionID: "a b#c/d"))
        XCTAssertTrue(url.absoluteString.contains("#/session/"))
        XCTAssertFalse(url.absoluteString.contains(" "))
        XCTAssertFalse(url.absoluteString.contains("#c"))
    }

    func testHomeURLIsBase() {
        XCTAssertEqual(DeepLink.homeURL(baseURL: base), base)
    }
}

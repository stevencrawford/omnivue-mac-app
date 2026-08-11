import XCTest
@testable import OmnivueStatusBarCore

final class UpgradeClientTests: XCTestCase {
    // MARK: - check parsing

    func testCheckUpdateAvailable() {
        let line = "omnivue: update available: v1.2.0 (current: v0.2.1)"
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: line, exitCode: 0),
            .updateAvailable(latest: "v1.2.0", current: "v0.2.1")
        )
    }

    func testCheckAlreadyUpToDate() {
        let line = "omnivue: already up to date (v0.2.1)"
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: line, exitCode: 0),
            .upToDate(current: "v0.2.1")
        )
    }

    func testCheckCurrentNewerThanLatest() {
        let line = "omnivue: current version (v0.3.0) is newer than latest release (v0.2.1)"
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: line, exitCode: 0),
            .upToDate(current: "v0.3.0")
        )
    }

    func testCheckNonZeroExitBeatsOutput() {
        let line = "Error: checking for updates: network unreachable"
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: line, exitCode: 1),
            .error(line)
        )
    }

    func testCheckUnrecognizedZeroExit() {
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: "gibberish", exitCode: 0),
            .error("gibberish")
        )
    }

    func testCheckEmptyOutputWithFailure() {
        XCTAssertEqual(
            UpgradeClient.parseCheck(stderr: "", exitCode: 1),
            .error("update check failed")
        )
    }

    // MARK: - upgrade parsing

    func testUpgradeSuccess() {
        let line = "omnivue: upgraded from v0.2.1 to v1.2.0"
        XCTAssertEqual(
            UpgradeClient.parseUpgrade(stderr: line, exitCode: 0),
            .upgraded(from: "v0.2.1", to: "v1.2.0")
        )
    }

    func testUpgradeAlreadyUpToDate() {
        let line = "omnivue: already up to date (v0.2.1)"
        XCTAssertEqual(
            UpgradeClient.parseUpgrade(stderr: line, exitCode: 0),
            .message(line)
        )
    }

    func testUpgradeNonZeroExit() {
        let line = "Error: download failed: http 404"
        XCTAssertEqual(
            UpgradeClient.parseUpgrade(stderr: line, exitCode: 1),
            .error(line)
        )
    }
}
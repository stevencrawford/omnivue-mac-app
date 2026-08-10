import XCTest
@testable import OmnivueStatusBarCore

final class NotificationSettingsTests: XCTestCase {
    func testDecodesServerSettings() throws {
        let json = """
        {
          "enabled": true,
          "kinds": ["question", "task_complete"],
          "scope": "all",
          "inAppToast": true,
          "sidebarBadge": true,
          "browserNotify": false,
          "quietHoursEnabled": true,
          "quietHoursStart": "22:00",
          "quietHoursEnd": "08:00",
          "autoDismissSec": 8,
          "excludeActiveView": true,
          "enabledAt": 0
        }
        """
        let settings = try JSONDecoder().decode(NotificationSettings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.enabled)
        XCTAssertEqual(settings.effectiveKinds, ["question", "task_complete"])
        XCTAssertTrue(settings.quietEnabled)
        XCTAssertEqual(settings.quietStart, "22:00")
    }

    func testShouldDeliverRespectsMasterSwitch() {
        var settings = NotificationSettings()
        settings.enabled = false
        settings.kinds = ["question"]
        XCTAssertFalse(settings.shouldDeliver(kind: "question"))
    }

    func testShouldDeliverRespectsKinds() {
        var settings = NotificationSettings()
        settings.enabled = true
        settings.kinds = ["question"]
        XCTAssertTrue(settings.shouldDeliver(kind: "question"))
        XCTAssertFalse(settings.shouldDeliver(kind: "task_complete"))
    }

    func testShouldDeliverRespectsQuietHours() throws {
        var settings = NotificationSettings()
        settings.enabled = true
        settings.kinds = ["question"]
        settings.quietHoursEnabled = true
        settings.quietHoursStart = "22:00"
        settings.quietHoursEnd = "08:00"

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let quiet = try XCTUnwrap(calendar.date(from: DateComponents(hour: 23, minute: 0)))
        let busy = try XCTUnwrap(calendar.date(from: DateComponents(hour: 12, minute: 0)))

        XCTAssertFalse(settings.shouldDeliver(kind: "question", at: quiet))
        XCTAssertTrue(settings.shouldDeliver(kind: "question", at: busy))
    }

    func testDefaultsUseQuestionKinds() {
        let settings = NotificationSettings()
        XCTAssertTrue(settings.effectiveKinds.contains("question"))
        XCTAssertTrue(settings.effectiveKinds.contains("task_complete"))
    }
}

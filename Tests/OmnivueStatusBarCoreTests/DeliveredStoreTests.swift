import XCTest
@testable import OmnivueStatusBarCore

final class DeliveredStoreTests: XCTestCase {
    private var suiteName = ""

    override func setUp() {
        super.setUp()
        suiteName = "omnivue-test-\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeStore() -> DeliveredStore {
        DeliveredStore(defaults: UserDefaults(suiteName: suiteName)!)
    }

    func testTracksDeliveredIDs() {
        let store = makeStore()
        XCTAssertFalse(store.contains("n1"))
        store.insert("n1")
        XCTAssertTrue(store.contains("n1"))
        XCTAssertFalse(store.contains("n2"))
    }

    func testInsertIsIdempotent() {
        let store = makeStore()
        store.insert("n1")
        store.insert("n1")
        let count = (UserDefaults(suiteName: suiteName)!.stringArray(forKey: "omnivue-delivered-notifications") ?? []).count
        XCTAssertEqual(count, 1)
    }
}

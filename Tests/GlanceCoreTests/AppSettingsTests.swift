import XCTest
@testable import GlanceCore

@MainActor
final class AppSettingsTests: XCTestCase {
    func freshDefaults() -> UserDefaults { UserDefaults(suiteName: "glance-tests-\(UUID().uuidString)")! }

    func test_defaults() {
        let s = AppSettings(defaults: freshDefaults())
        XCTAssertEqual(s.tabListIDs, [])
        XCTAssertEqual(s.hotkey, .default)
        XCTAssertEqual(s.hotkey.display, "⌥Space")
        XCTAssertFalse(s.didSetUpLoginItem)
    }

    func test_persistsAcrossInstances() {
        let d = freshDefaults()
        let s = AppSettings(defaults: d)
        s.tabListIDs = ["long", "inbox"]
        s.hotkey = Hotkey(keyCode: 40, carbonModifiers: 0x0100, display: "⌘K")
        s.didSetUpLoginItem = true
        let again = AppSettings(defaults: d)
        XCTAssertEqual(again.tabListIDs, ["long", "inbox"])
        XCTAssertEqual(again.hotkey.display, "⌘K")
        XCTAssertTrue(again.didSetUpLoginItem)
    }

    func test_setTab_isIdempotent() {
        let s = AppSettings(defaults: freshDefaults())
        s.setTab("a", enabled: true)
        s.setTab("a", enabled: true)
        s.setTab("b", enabled: true)
        XCTAssertEqual(s.tabListIDs, ["a", "b"])
        s.setTab("a", enabled: false)
        XCTAssertEqual(s.tabListIDs, ["b"])
    }

    func test_moveTabs() {
        let s = AppSettings(defaults: freshDefaults())
        s.tabListIDs = ["a", "b", "c"]
        s.moveTabs(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(s.tabListIDs, ["c", "a", "b"])
        s.moveTabs(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        XCTAssertEqual(s.tabListIDs, ["a", "b", "c"])
    }
}

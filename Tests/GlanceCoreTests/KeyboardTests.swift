import XCTest
@testable import GlanceCore

final class KeyCommandMappingTests: XCTestCase {
    func key(_ code: UInt16, _ chars: String? = nil, cmd: Bool = false, opt: Bool = false,
             shift: Bool = false, ctrl: Bool = false) -> KeyCommand? {
        KeyCommand.from(keyCode: code, characters: chars, command: cmd, option: opt, shift: shift, control: ctrl)
    }

    func test_mapping() {
        XCTAssertEqual(key(53), .escape)
        XCTAssertEqual(key(36), .returnKey)
        XCTAssertEqual(key(76), .returnKey)
        XCTAssertEqual(key(36, opt: true), .optionReturn)
        XCTAssertNil(key(36, cmd: true))
        XCTAssertEqual(key(49, " "), .space)
        XCTAssertNil(key(49, " ", cmd: true))
        XCTAssertEqual(key(126), .up)
        XCTAssertEqual(key(125), .down)
        XCTAssertNil(key(125, shift: true))
        XCTAssertEqual(key(51, cmd: true), .commandDelete)
        XCTAssertNil(key(51))
        XCTAssertEqual(key(6, "z", cmd: true), .undo)
        XCTAssertEqual(key(6, "Z", cmd: true, shift: true), .redo)
        XCTAssertEqual(key(20, "3", cmd: true), .commandDigit(3))
        XCTAssertNil(key(29, "0", cmd: true))
        XCTAssertNil(key(0, "a", cmd: true))
        XCTAssertNil(key(53, ctrl: true))
    }
}

@MainActor
final class PanelKeyboardTests: XCTestCase {
    func threeItems(tabs: [String] = []) -> Fixture {
        Fixture(reminders: [
            T.item("a", "A", due: T.at("2026-12-08 11:00")),
            T.item("b", "B", due: T.at("2026-12-08 12:00")),
            T.item("c", "C", due: T.at("2026-12-08 13:00")),
        ], tabs: tabs)
    }

    func test_arrowsMoveBetweenInputAndList() {
        let f = threeItems()
        XCTAssertTrue(f.vm.handle(.down))
        XCTAssertEqual(f.vm.focus, .list)
        XCTAssertEqual(f.vm.selectedID, "a")
        f.vm.handle(.down)
        f.vm.handle(.down)
        f.vm.handle(.down)
        XCTAssertEqual(f.vm.selectedID, "c")
        f.vm.handle(.up)
        XCTAssertEqual(f.vm.selectedID, "b")
        f.vm.handle(.up)
        f.vm.handle(.up)
        XCTAssertEqual(f.vm.focus, .input)
        XCTAssertNil(f.vm.selectedID)
        XCTAssertFalse(f.vm.handle(.up))
    }

    func test_spaceTogglesOnlyInList() {
        let f = threeItems()
        XCTAssertFalse(f.vm.handle(.space))
        f.vm.handle(.down)
        XCTAssertTrue(f.vm.handle(.space))
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, true)
    }

    func test_returnEditsAndCommits_escapeCancels() {
        let f = threeItems()
        f.vm.handle(.down)
        f.vm.handle(.returnKey)
        XCTAssertEqual(f.vm.editingID, "a")
        f.vm.editText = "A2"
        f.vm.handle(.returnKey)
        XCTAssertEqual(f.store.item(id: "a")?.title, "A2")
        f.vm.handle(.returnKey)
        f.vm.editText = "nope"
        var hidden = false
        f.vm.onRequestHide = { hidden = true }
        f.vm.handle(.escape)
        XCTAssertNil(f.vm.editingID)
        XCTAssertFalse(hidden)
        XCTAssertEqual(f.store.item(id: "a")?.title, "A2")
    }

    func test_escapeHides() {
        let f = threeItems()
        var hidden = false
        f.vm.onRequestHide = { hidden = true }
        XCTAssertTrue(f.vm.handle(.escape))
        XCTAssertTrue(hidden)
    }

    func test_returnInInputSubmits_optionReturnIsVerbatim() {
        let f = Fixture()
        f.vm.inputText = "pay rent friday"
        f.vm.handle(.returnKey)
        XCTAssertEqual(f.store.reminders.last?.due, T.day("2026-12-11"))
        f.vm.inputText = "read friday"
        f.vm.handle(.optionReturn)
        XCTAssertEqual(f.store.reminders.last?.title, "read friday")
    }

    func test_commandDigitSwitchesTabs() {
        let f = threeItems(tabs: ["long"])
        f.vm.handle(.commandDigit(2))
        XCTAssertEqual(f.vm.selectedTab, .upcoming)
        f.vm.handle(.commandDigit(3))
        XCTAssertEqual(f.vm.selectedTab, .list("long"))
        XCTAssertTrue(f.vm.handle(.commandDigit(5)))
        XCTAssertEqual(f.vm.selectedTab, .list("long"))
        f.vm.handle(.commandDigit(1))
        XCTAssertEqual(f.vm.selectedTab, .today)
    }

    func test_undoShortcutOnlyWhenNotTyping() {
        let f = threeItems()
        f.vm.handle(.down)
        f.vm.handle(.space)
        f.vm.requestInputFocus()
        f.vm.inputText = "typing"
        XCTAssertFalse(f.vm.handle(.undo))
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, true)
        f.vm.inputText = ""
        XCTAssertTrue(f.vm.handle(.undo))
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, false)
        XCTAssertTrue(f.vm.handle(.redo))
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, true)
    }

    func test_commandDeleteRemovesSelectedAndSelectsNext() {
        let f = threeItems()
        f.vm.handle(.down)
        f.vm.handle(.down)
        XCTAssertEqual(f.vm.selectedID, "b")
        XCTAssertTrue(f.vm.handle(.commandDelete))
        XCTAssertNil(f.store.item(id: "b"))
        XCTAssertEqual(f.vm.selectedID, "c")
        f.vm.handle(.commandDelete)
        XCTAssertEqual(f.vm.selectedID, "a")
        f.vm.handle(.commandDelete)
        XCTAssertNil(f.vm.selectedID)
        XCTAssertEqual(f.vm.focus, .input)
    }
}

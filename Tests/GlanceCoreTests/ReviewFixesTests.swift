import AppKit
import XCTest
@testable import GlanceCore

/// Regression tests for findings from the whole-branch review.
@MainActor
final class ReviewFixesTests: XCTestCase {
    // I1: saving an unchanged edit must not re-parse the title.
    func test_edit_unchangedReturn_isNoOp() {
        let f = Fixture(reminders: [T.item("a", "monday meeting notes", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "monday meeting notes")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
        XCTAssertFalse(f.vm.undoManager.canUndo)
    }

    // I1: a date phrase already in the title is not re-applied when other words change.
    func test_edit_dateWordAlreadyInTitle_isKept() {
        let f = Fixture(reminders: [T.item("a", "sat exam", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "sat exam prep"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "sat exam prep")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
    }

    // I1: a new date phrase still changes the date.
    func test_edit_newDatePhrase_stillApplies() {
        let f = Fixture(reminders: [T.item("a", "monday meeting notes", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "monday meeting notes tomorrow"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "monday meeting notes")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-09"))
    }

    // I1: ⌥Return in the edit field saves verbatim.
    func test_edit_optionReturn_savesVerbatim() {
        let f = Fixture(reminders: [T.item("a", "Call bank", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Call bank friday"
        XCTAssertTrue(f.vm.handle(.optionReturn))
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank friday")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
        XCTAssertNil(f.vm.editingID)
    }

    // I2: a failed edit keeps the user's text and stays in edit mode.
    func test_edit_writeFailure_keepsTypedText() {
        let f = Fixture(reminders: [T.item("a", "Call bank", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Call the bank about the mortgage"
        f.store.failWrites = true
        f.vm.commitEdit()
        XCTAssertEqual(f.vm.editingID, "a")
        XCTAssertEqual(f.vm.editText, "Call the bank about the mortgage")
        XCTAssertEqual(f.vm.focus, .editing)
        XCTAssertEqual(f.vm.errorMessage, "Couldn't save to Reminders.")
    }

    // I3: the app menu provides the standard text editing commands.
    func test_editMenu_hasStandardTextCommands() {
        let menu = EditMenu.makeMainMenu()
        let edit = menu.items.compactMap(\.submenu).first { $0.title == "Edit" }
        let actions = Set(edit?.items.compactMap { $0.action.map(NSStringFromSelector) } ?? [])
        for name in ["undo:", "redo:", "cut:", "copy:", "paste:", "selectAll:"] {
            XCTAssertTrue(actions.contains(name), "missing \(name)")
        }
        let paste = edit?.items.first { $0.action == #selector(NSText.paste(_:)) }
        XCTAssertEqual(paste?.keyEquivalent, "v")
    }

    // I4: clicking the input while editing saves the edit and moves focus to the input.
    func test_inputFieldFocused_whileEditing_commitsAndFocusesInput() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "A2"
        f.vm.textFieldFocused(.input)
        XCTAssertEqual(f.store.item(id: "a")?.title, "A2")
        XCTAssertNil(f.vm.editingID)
        XCTAssertEqual(f.vm.focus, .input)
        XCTAssertNil(f.vm.selectedID)
    }

    // I4: focusing the edit field syncs the view model back to .editing.
    func test_editFieldFocused_setsEditingFocus() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.focus = .input
        f.vm.textFieldFocused(.editing)
        XCTAssertEqual(f.vm.focus, .editing)
        f.vm.editText = "A3"
        f.vm.handle(.returnKey)
        XCTAssertEqual(f.store.item(id: "a")?.title, "A3")
        XCTAssertTrue(f.store.reminders.allSatisfy { $0.title != "" })
    }

    // M5 (re-graded): possessive day words are not dates.
    func test_parser_possessiveDayWordIsText() {
        let p = DateParser(calendar: T.calendar)
        XCTAssertEqual(p.parse("finish today's report", now: T.now), ParsedInput(title: "finish today's report", due: nil))
        XCTAssertEqual(p.parse("review monday’s notes", now: T.now), ParsedInput(title: "review monday’s notes", due: nil))
    }

    // M2 (re-graded, spec §5.2): undoing a delete restores completion state.
    func test_undoDelete_restoresCompletion() {
        let f = Fixture(reminders: [T.item("a", "Task", due: T.day("2026-12-08"))])
        f.vm.toggleCompleted(id: "a")
        f.vm.deleteItem(id: "a")
        f.vm.undo()
        let restored = f.store.all.first
        XCTAssertEqual(restored?.title, "Task")
        XCTAssertEqual(restored?.isCompleted, true)
    }
}

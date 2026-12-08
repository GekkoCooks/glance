import XCTest
@testable import GlanceCore

@MainActor
final class PanelViewModelActionsTests: XCTestCase {
    func todayFixture() -> Fixture {
        Fixture(reminders: [T.item("a", "Call bank", due: T.day("2026-12-08"))], tabs: ["long"])
    }

    // MARK: Completion

    func test_complete_showsCheckedThenFadesOut() {
        let f = todayFixture()
        f.vm.toggleCompleted(id: "a")
        XCTAssertEqual(f.vm.rows.map(\.isCompleted), [true])
        XCTAssertEqual(f.vm.todayCount, 0)
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, true)
        f.scheduler.runAll()
        XCTAssertTrue(f.vm.rows.isEmpty)
    }

    func test_toggleAgainWithinWindow_uncompletes() {
        let f = todayFixture()
        f.vm.toggleCompleted(id: "a")
        f.vm.toggleCompleted(id: "a")
        XCTAssertEqual(f.vm.rows.map(\.isCompleted), [false])
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, false)
        f.scheduler.runAll()
        XCTAssertEqual(f.vm.rows.map(\.id), ["a"])
    }

    func test_rapidRetoggle_staleTimerDoesNotHideRow() {
        let f = todayFixture()
        f.vm.toggleCompleted(id: "a")
        f.vm.toggleCompleted(id: "a")
        f.vm.toggleCompleted(id: "a")
        f.scheduler.runFirst()
        XCTAssertEqual(f.vm.rows.map(\.isCompleted), [true])
        f.scheduler.runAll()
        XCTAssertTrue(f.vm.rows.isEmpty)
    }

    func test_completeKeepsSelection() {
        let f = todayFixture()
        f.vm.select(id: "a")
        f.vm.toggleCompleted(id: "a")
        XCTAssertEqual(f.vm.selectedID, "a")
    }

    func test_undoCompleteAfterFade_restoresTask_andRedo() {
        let f = todayFixture()
        f.vm.toggleCompleted(id: "a")
        f.scheduler.runAll()
        f.vm.undo()
        XCTAssertEqual(f.vm.rows.map(\.id), ["a"])
        XCTAssertEqual(f.vm.rows.first?.isCompleted, false)
        f.vm.redo()
        XCTAssertEqual(f.store.item(id: "a")?.isCompleted, true)
    }

    // MARK: Editing

    func test_edit_renames() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        XCTAssertEqual(f.vm.focus, .editing)
        XCTAssertEqual(f.vm.editText, "Call bank")
        f.vm.editText = "Call the bank"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call the bank")
        XCTAssertNil(f.vm.editingID)
        XCTAssertEqual(f.vm.focus, .list)
    }

    func test_edit_withDatePhrase_changesTitleAndDue() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Call bank friday 3pm"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-11 15:00"))
    }

    func test_edit_onlyDate_keepsTitle() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        f.vm.editText = "tomorrow"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-09"))
    }

    func test_edit_cancel_changesNothing() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Something else"
        f.vm.cancelEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank")
        XCTAssertNil(f.vm.editingID)
    }

    func test_edit_itemDeletedElsewhere_endsEditWithoutWriting() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        f.store.externalUpdate { items, _ in items.removeAll() }
        XCTAssertNil(f.vm.editingID)
        f.vm.editText = "x"
        f.vm.commitEdit()
        XCTAssertNil(f.vm.errorMessage)
        XCTAssertTrue(f.store.all.isEmpty)
    }

    func test_undoEdit_revertsTitleAndDueInOneStep() {
        let f = todayFixture()
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Ring bank friday 3pm"
        f.vm.commitEdit()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Ring bank")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-11 15:00"))
        f.vm.undo()
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
        XCTAssertFalse(f.vm.undoManager.canUndo)
    }

    func test_selectAnotherRowWhileEditing_commitsEdit() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08")),
                                    T.item("b", "B", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "A2"
        f.vm.select(id: "b")
        XCTAssertEqual(f.store.item(id: "a")?.title, "A2")
        XCTAssertEqual(f.vm.selectedID, "b")
    }

    func test_failedRename_keepsOriginal_andShowsError() {
        let f = todayFixture()
        f.store.failWrites = true
        f.vm.rename(id: "a", to: "New")
        XCTAssertEqual(f.store.item(id: "a")?.title, "Call bank")
        XCTAssertEqual(f.vm.errorMessage, "Couldn't save to Reminders.")
        XCTAssertFalse(f.vm.undoManager.canUndo)
    }

    // MARK: Dates

    func test_duePresets() {
        let f = todayFixture()
        f.vm.applyPreset(.tomorrow, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-09"))
        f.vm.applyPreset(.nextWeek, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-14"))
        f.vm.applyPreset(.today, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
        f.vm.applyPreset(.none, id: "a")
        XCTAssertNil(f.store.item(id: "a")?.due)
        f.vm.undo()
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-08"))
    }

    func test_setCustomDue() {
        let f = todayFixture()
        f.vm.datePickerID = "a"
        f.vm.setCustomDue(id: "a", date: T.date("2026-12-20 09:30"), includeTime: true)
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-20 09:30"))
        XCTAssertNil(f.vm.datePickerID)
        f.vm.setCustomDue(id: "a", date: T.date("2026-12-20 09:30"), includeTime: false)
        XCTAssertEqual(f.store.item(id: "a")?.due, T.day("2026-12-20"))
    }

    func test_defaultPickerDate_isNextWholeHour() {
        let f = todayFixture()
        f.clock.now = T.date("2026-12-08 10:20")
        XCTAssertEqual(f.vm.defaultPickerDate, T.date("2026-12-08 11:00"))
    }

    // MARK: Move & delete

    func test_move_andUndo() {
        let f = todayFixture()
        f.vm.move(id: "a", toList: "long")
        XCTAssertEqual(f.store.item(id: "a")?.listID, "long")
        f.vm.undo()
        XCTAssertEqual(f.store.item(id: "a")?.listID, "inbox")
    }

    func test_moveTargets_excludeReadOnly() {
        let f = todayFixture()
        XCTAssertEqual(f.vm.moveTargets.map(\.id), ["inbox", "long"])
    }

    func test_delete_undo_redo() {
        let f = todayFixture()
        f.vm.selectedID = "a"
        f.vm.deleteItem(id: "a")
        XCTAssertTrue(f.store.reminders.isEmpty)
        XCTAssertNil(f.vm.selectedID)
        f.vm.undo()
        let restored = f.store.reminders.first
        XCTAssertEqual(restored?.title, "Call bank")
        XCTAssertEqual(restored?.listID, "inbox")
        XCTAssertEqual(restored?.due, T.day("2026-12-08"))
        f.vm.redo()
        XCTAssertTrue(f.store.reminders.isEmpty)
    }

    func test_undoAdd_removesIt() {
        let f = Fixture()
        f.vm.inputText = "Milk"
        f.vm.submitInput()
        XCTAssertEqual(f.store.reminders.count, 1)
        f.vm.undo()
        XCTAssertTrue(f.store.reminders.isEmpty)
        f.vm.redo()
        XCTAssertEqual(f.store.reminders.first?.title, "Milk")
    }
}

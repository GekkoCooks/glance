import XCTest
@testable import GlanceCore

@MainActor
final class PanelViewModelBasicsTests: XCTestCase {
    func test_tabs_todayFirstThenConfiguredListsInOrder() {
        let f = Fixture(tabs: ["long", "inbox"])
        XCTAssertEqual(f.vm.tabs.map(\.title), ["Today", "Upcoming", "Long Term", "Inbox"])
    }

    func test_tabs_deletedListDisappears_andSelectionFallsBackToToday() {
        let f = Fixture(tabs: ["long"])
        f.vm.selectTab(.list("long"))
        XCTAssertEqual(f.vm.selectedTab, .list("long"))
        f.store.externalUpdate { _, lists in lists.removeAll { $0.id == "long" } }
        XCTAssertEqual(f.vm.tabs.map(\.tab), [.today, .upcoming])
        XCTAssertEqual(f.vm.selectedTab, .today)
    }

    func test_todayRows_orderLabelsAndColors() {
        let f = Fixture(reminders: [
            T.item("a", "No time today", due: T.day("2026-12-08")),
            T.item("b", "Call bank", due: T.at("2026-12-08 14:00")),
            T.item("c", "Submit assignment", list: "long", due: T.day("2026-12-07")),
            T.item("d", "Tomorrow thing", due: T.day("2026-12-09")),
            T.item("e", "Someday"),
        ])
        let rows = f.vm.rows
        XCTAssertEqual(rows.map(\.id), ["c", "b", "a"])
        XCTAssertEqual(rows.map(\.label), ["Yesterday", "2:00 PM", nil])
        XCTAssertEqual(rows.map(\.isOverdue), [true, false, false])
        XCTAssertEqual(rows[0].listColorHex, "#FF9500")
        XCTAssertEqual(f.vm.todayCount, 3)
        XCTAssertEqual(f.vm.tabs.first?.badge, 3)
    }

    func test_listRows_showDateLabels() {
        let f = Fixture(reminders: [
            T.item("a", "Undated", list: "long"),
            T.item("b", "Dated", list: "long", due: T.day("2026-12-09")),
            T.item("c", "Late", list: "long", due: T.day("2026-12-01")),
        ], tabs: ["long"])
        f.vm.selectTab(.list("long"))
        XCTAssertEqual(f.vm.rows.map(\.id), ["c", "b", "a"])
        XCTAssertEqual(f.vm.rows.map(\.label), ["Dec 1", "Tomorrow", nil])
        XCTAssertEqual(f.vm.rows.map(\.isOverdue), [true, false, false])
    }

    func test_add_onToday_defaultsToDueTodayInDefaultList() {
        let f = Fixture()
        f.vm.inputText = "Buy groceries"
        f.vm.submitInput()
        let added = f.store.reminders.first
        XCTAssertEqual(added?.title, "Buy groceries")
        XCTAssertEqual(added?.listID, "inbox")
        XCTAssertEqual(added?.due, T.day("2026-12-08"))
        XCTAssertEqual(f.vm.inputText, "")
    }

    func test_add_onToday_usesParsedDate() {
        let f = Fixture()
        f.vm.inputText = "gym tomorrow 6am"
        f.vm.submitInput()
        XCTAssertEqual(f.store.reminders.first?.title, "gym")
        XCTAssertEqual(f.store.reminders.first?.due, T.at("2026-12-09 06:00"))
    }

    func test_add_onListTab_hasNoDueUnlessTyped() {
        let f = Fixture(tabs: ["long"])
        f.vm.selectTab(.list("long"))
        f.vm.inputText = "Learn piano"
        f.vm.submitInput()
        XCTAssertEqual(f.store.reminders.first?.listID, "long")
        XCTAssertNil(f.store.reminders.first?.due)
    }

    func test_add_dateOnlyInput_isRejected_andTextKept() {
        let f = Fixture()
        f.vm.inputText = "tomorrow"
        f.vm.submitInput()
        XCTAssertTrue(f.store.reminders.isEmpty)
        XCTAssertEqual(f.vm.inputText, "tomorrow")
    }

    func test_add_verbatim_skipsDateParsing() {
        let f = Fixture()
        f.vm.inputText = "read friday"
        f.vm.submitInput(verbatim: true)
        XCTAssertEqual(f.store.reminders.first?.title, "read friday")
        XCTAssertEqual(f.store.reminders.first?.due, T.day("2026-12-08"))
    }

    func test_add_onReadOnlyList_doesNothing() {
        let f = Fixture(tabs: ["shared"])
        f.vm.selectTab(.list("shared"))
        XCTAssertFalse(f.vm.currentListIsWritable)
        f.vm.inputText = "x"
        f.vm.submitInput()
        XCTAssertTrue(f.store.reminders.isEmpty)
    }

    func test_add_withoutDefaultList_usesFirstWritableList() {
        let f = Fixture(lists: [Fixture.shared, Fixture.long, Fixture.inbox], defaultListID: nil)
        f.vm.inputText = "x"
        f.vm.submitInput()
        XCTAssertEqual(f.store.reminders.first?.listID, "long")
    }

    func test_inputPreview() {
        let f = Fixture()
        f.vm.inputText = "gym tomorrow 6am"
        XCTAssertEqual(f.vm.inputChips?.dueLabel, "Tomorrow, 6:00 AM")
        f.vm.inputText = "call 2pm"
        XCTAssertEqual(f.vm.inputChips?.dueLabel, "Today, 2:00 PM")
        f.vm.inputText = "buy milk"
        XCTAssertEqual(f.vm.inputChips?.dueIsParsed, false)
        f.vm.inputText = "   "
        XCTAssertNil(f.vm.inputChips)
    }

    func test_writeFailure_showsMessage_keepsInput_thenClears() {
        let f = Fixture()
        f.store.failWrites = true
        f.vm.inputText = "Pay rent"
        f.vm.submitInput()
        XCTAssertEqual(f.vm.errorMessage, "Couldn't save to Reminders.")
        XCTAssertEqual(f.vm.inputText, "Pay rent")
        f.scheduler.runAll()
        XCTAssertNil(f.vm.errorMessage)
    }

    func test_midnightRollover_movesTomorrowIntoToday() {
        let f = Fixture(reminders: [
            T.item("t", "Tomorrow thing", due: T.day("2026-12-09")),
            T.item("d", "Today thing", due: T.day("2026-12-08")),
        ])
        XCTAssertEqual(f.vm.rows.map(\.id), ["d"])
        f.clock.now = T.date("2026-12-09 00:05")
        f.vm.refreshClock()
        XCTAssertEqual(f.vm.rows.map(\.id), ["d", "t"])
        XCTAssertEqual(f.vm.rows.first?.label, "Yesterday")
    }

    func test_externalChange_selectedItemRemoved_clearsSelection() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.selectedID = "a"
        f.store.externalUpdate { items, _ in items.removeAll() }
        XCTAssertNil(f.vm.selectedID)
    }

    func test_panelDidShow_resetsToInput() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.selectedID = "a"
        f.vm.focus = .list
        let before = f.vm.focusRequest
        f.vm.panelDidShow()
        XCTAssertEqual(f.vm.focus, .input)
        XCTAssertNil(f.vm.selectedID)
        XCTAssertGreaterThan(f.vm.focusRequest, before)
    }
}

import XCTest
@testable import GlanceCore

// MARK: - Quick-add tokens

final class InputParserTests: XCTestCase {
    let lists = [
        ReminderList(id: "c", title: "College", colorHex: "#FF9500"),
        ReminderList(id: "l", title: "Long Term", colorHex: "#34C759"),
        ReminderList(id: "s", title: "Shared", isWritable: false),
    ]
    var parser: InputParser { InputParser(calendar: T.calendar) }

    func test_listTokenMatchesByPrefix_andIsRemovedFromTitle() {
        let p = parser.parse("essay draft #col", now: T.now, lists: lists)
        XCTAssertEqual(p.title, "essay draft")
        XCTAssertEqual(p.listID, "c")
        XCTAssertNil(p.unknownList)
    }

    func test_listTokenIgnoresSpacesAndCase() {
        XCTAssertEqual(parser.parse("plan #longterm", now: T.now, lists: lists).listID, "l")
        XCTAssertEqual(parser.parse("plan #Long-Term", now: T.now, lists: lists).listID, "l")
    }

    func test_readOnlyListsAreNotTargets() {
        let p = parser.parse("x #shared", now: T.now, lists: lists)
        XCTAssertNil(p.listID)
        XCTAssertEqual(p.unknownList, "shared")
    }

    func test_unknownListStaysInTitle() {
        let p = parser.parse("be #1 at chess", now: T.now, lists: lists)
        XCTAssertEqual(p.title, "be #1 at chess")
        XCTAssertNil(p.listID)
        XCTAssertEqual(p.unknownList, "1")
    }

    func test_priorityTokens() {
        XCTAssertEqual(parser.parse("pay rent !!!", now: T.now, lists: lists).priority, 1)
        XCTAssertEqual(parser.parse("pay rent !!", now: T.now, lists: lists).priority, 5)
        XCTAssertEqual(parser.parse("! pay rent", now: T.now, lists: lists).priority, 9)
        let p = parser.parse("wow! nice", now: T.now, lists: lists)
        XCTAssertEqual(p.priority, 0)
        XCTAssertEqual(p.title, "wow! nice")
    }

    func test_tokensCombineWithDates() {
        let p = parser.parse("essay #college !! friday 5pm", now: T.now, lists: lists)
        XCTAssertEqual(p.title, "essay")
        XCTAssertEqual(p.listID, "c")
        XCTAssertEqual(p.priority, 5)
        XCTAssertEqual(p.due, T.at("2026-12-11 17:00"))
    }

    func test_quotedTokensAreText() {
        let p = parser.parse(##"tweet "#college !!""##, now: T.now, lists: lists)
        XCTAssertNil(p.listID)
        XCTAssertEqual(p.priority, 0)
    }

    func test_verbatimSkipsDatesButKeepsTokens() {
        let p = parser.parse("read friday #col", now: T.now, lists: lists, verbatim: true)
        XCTAssertEqual(p.title, "read friday")
        XCTAssertNil(p.due)
        XCTAssertEqual(p.listID, "c")
    }

    func test_listQuery_isTheTrailingPartialToken() {
        XCTAssertEqual(InputParser.listQuery(in: "essay #co"), "co")
        XCTAssertEqual(InputParser.listQuery(in: "essay #"), "")
        XCTAssertNil(InputParser.listQuery(in: "essay #co "))
        XCTAssertNil(InputParser.listQuery(in: "essay"))
    }
}

// MARK: - Labels

final class RedesignFormatterTests: XCTestCase {
    func test_recentPastDaysUseWeekday() {
        let f = DueFormatter(calendar: T.calendar, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(f.label(T.day("2026-12-05"), now: T.now), "Sat")
        XCTAssertEqual(f.label(T.day("2026-12-01"), now: T.now), "Dec 1")
    }

    func test_upcomingQuery_nextSevenDaysByDue() {
        let items = [
            T.item("a", "Today", due: T.day("2026-12-08")),
            T.item("b", "Thu 9", due: T.at("2026-12-10 09:00")),
            T.item("c", "Tomorrow", due: T.day("2026-12-09")),
            T.item("d", "Next Tue", due: T.day("2026-12-15")),
            T.item("e", "Too far", due: T.day("2026-12-16")),
            T.item("f", "Undated"),
        ]
        XCTAssertEqual(TaskQuery.upcoming(items, now: T.now, calendar: T.calendar).map(\.id), ["c", "b", "d"])
    }
}

// MARK: - View model

@MainActor
final class RedesignViewModelTests: XCTestCase {
    // Tabs and sections

    func test_upcomingTabSitsAfterToday_andCanBeTurnedOff() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-09"))], tabs: ["long"])
        XCTAssertEqual(f.vm.tabs.map(\.title), ["Today", "Upcoming", "Long Term"])
        XCTAssertEqual(f.vm.tabs[1].badge, 1)
        f.settings.showUpcoming = false
        XCTAssertEqual(f.vm.tabs.map(\.title), ["Today", "Long Term"])
        XCTAssertTrue(AppSettings(defaults: UserDefaults(suiteName: "glance-up-\(UUID())")!).showUpcoming)
    }

    func test_upcomingSectionsAreGroupedByDay() {
        let f = Fixture(reminders: [
            T.item("a", "Wed", due: T.day("2026-12-09")),
            T.item("b", "Thu", due: T.at("2026-12-10 09:00")),
            T.item("c", "Wed 2", due: T.at("2026-12-09 14:00")),
        ])
        f.vm.selectTab(.upcoming)
        XCTAssertEqual(f.vm.sections.map(\.title), ["Tomorrow", "Thursday"])
        XCTAssertEqual(f.vm.sections.map(\.detail), ["Dec 9", "Dec 10"])
        XCTAssertEqual(f.vm.sections[0].rows.map(\.id), ["a", "c"])
        XCTAssertEqual(f.vm.sections[0].rows.map(\.label), [nil, "2:00 PM"])
        XCTAssertEqual(f.vm.rows.map(\.id), ["a", "c", "b"])
    }

    func test_listTabSeparatesUndated() {
        let f = Fixture(reminders: [
            T.item("a", "Undated", list: "long"),
            T.item("b", "Dated", list: "long", due: T.day("2026-12-09")),
        ], tabs: ["long"])
        f.vm.selectTab(.list("long"))
        XCTAssertEqual(f.vm.sections.map(\.title), [nil, "No date"])
    }

    func test_overdueShowsWhenItWasDue() {
        let f = Fixture(reminders: [T.item("a", "Late", due: T.day("2026-12-07"))])
        XCTAssertEqual(f.vm.rows.first?.label, "Yesterday")
        XCTAssertEqual(f.vm.rows.first?.isOverdue, true)
    }

    func test_rowsCarryPriorityRepeatAndNotes() {
        var item = T.item("a", "A", due: T.day("2026-12-08"))
        item.priority = 1
        item.isRecurring = true
        item.notes = "door code 1234"
        let f = Fixture(reminders: [item])
        let row = f.vm.rows[0]
        XCTAssertEqual(row.priorityMark, "!!!")
        XCTAssertTrue(row.item.isRecurring)
        XCTAssertTrue(row.hasNotes)
    }

    // Adding

    func test_placeholderNamesTheDestination() {
        let f = Fixture(tabs: ["long", "shared"])
        XCTAssertEqual(f.vm.inputPlaceholder, "Add to Today")
        f.vm.selectTab(.upcoming)
        XCTAssertEqual(f.vm.inputPlaceholder, "Add for tomorrow")
        f.vm.selectTab(.list("long"))
        XCTAssertEqual(f.vm.inputPlaceholder, "Add to Long Term")
        f.vm.selectTab(.list("shared"))
        XCTAssertEqual(f.vm.inputPlaceholder, "This list is read-only")
    }

    func test_chipsShowDefaultsAndParsedValues() {
        let f = Fixture()
        f.vm.inputText = "   "
        XCTAssertNil(f.vm.inputChips)
        f.vm.inputText = "buy milk"
        XCTAssertEqual(f.vm.inputChips, InputChips(dueLabel: "Today", dueIsParsed: false, listTitle: "Inbox",
                                                   listColorHex: "#007AFF", listIsParsed: false, unknownList: nil,
                                                   priority: 0, showsSkipHint: false))
        f.vm.inputText = "gym tomorrow 6am #long !!"
        XCTAssertEqual(f.vm.inputChips, InputChips(dueLabel: "Tomorrow, 6:00 AM", dueIsParsed: true, listTitle: "Long Term",
                                                   listColorHex: "#FF9500", listIsParsed: true, unknownList: nil,
                                                   priority: 5, showsSkipHint: true))
    }

    func test_addWithTokens_filesInListWithPriority() {
        let f = Fixture()
        f.vm.inputText = "essay #long !!!"
        f.vm.submitInput()
        let added = f.store.reminders.last
        XCTAssertEqual(added?.title, "essay")
        XCTAssertEqual(added?.listID, "long")
        XCTAssertEqual(added?.priority, 1)
        XCTAssertEqual(added?.due, T.day("2026-12-08"))
    }

    func test_addOnUpcoming_defaultsToTomorrow() {
        let f = Fixture()
        f.vm.selectTab(.upcoming)
        f.vm.inputText = "plan"
        f.vm.submitInput()
        XCTAssertEqual(f.store.reminders.last?.due, T.day("2026-12-09"))
    }

    func test_addLandingElsewhere_showsToastWithShow() {
        let f = Fixture(tabs: ["long"])
        f.vm.inputText = "essay #long next week"
        f.vm.submitInput()
        XCTAssertEqual(f.vm.toast?.message, "Added to Long Term, Mon")
        XCTAssertEqual(f.vm.toast?.actionTitle, "Show")
        f.vm.performToastAction()
        XCTAssertEqual(f.vm.selectedTab, .list("long"))
        XCTAssertEqual(f.vm.selectedID, f.store.reminders.last?.id)
        XCTAssertNil(f.vm.toast)
    }

    func test_addVisibleHere_showsNoToast_unlessFiledElsewhere() {
        let f = Fixture()
        f.vm.inputText = "milk"
        f.vm.submitInput()
        XCTAssertNil(f.vm.toast)
        f.vm.inputText = "essay #long"
        f.vm.submitInput()
        XCTAssertEqual(f.vm.toast?.message, "Added to Long Term, Today")
        XCTAssertEqual(f.vm.toast?.actionTitle, "Undo")
    }

    func test_listSuggestions_andTabCompletes() {
        let f = Fixture()
        f.vm.inputText = "essay #lo"
        XCTAssertEqual(f.vm.listSuggestions.map(\.id), ["long"])
        XCTAssertTrue(f.vm.handle(.tab))
        XCTAssertEqual(f.vm.inputText, "essay #longterm ")
        XCTAssertTrue(f.vm.listSuggestions.isEmpty)
        XCTAssertFalse(f.vm.handle(.tab))
    }

    func test_editUnderstandsListAndPriority() {
        let f = Fixture(reminders: [T.item("a", "Essay", due: T.day("2026-12-08"))])
        f.vm.beginEdit(id: "a")
        f.vm.editText = "Essay #long !"
        f.vm.commitEdit()
        let item = f.store.item(id: "a")
        XCTAssertEqual(item?.title, "Essay")
        XCTAssertEqual(item?.listID, "long")
        XCTAssertEqual(item?.priority, 9)
        f.vm.undo()
        XCTAssertEqual(f.store.item(id: "a")?.listID, "inbox")
        XCTAssertEqual(f.store.item(id: "a")?.priority, 0)
    }

    // Reschedule

    func test_rescheduleOptions() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.at("2026-12-08 14:00"))])
        let options = f.vm.rescheduleOptions(for: "a")
        XCTAssertEqual(options.map(\.title), ["In an hour", "This evening", "Tomorrow", "This weekend", "Next week", "Pick a date…"])
        XCTAssertEqual(options.map(\.detail), ["11:00 AM", "6:00 PM", "Wed, 2:00 PM", "Sat, 10:00 AM", "Mon, Dec 14", "Calendar"])
    }

    func test_rescheduleWithKeys() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.at("2026-12-08 14:00"))])
        f.vm.select(id: "a")
        XCTAssertTrue(f.vm.handle(.reschedule))
        XCTAssertEqual(f.vm.rescheduleID, "a")
        XCTAssertTrue(f.vm.handle(.digit(3)))
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-09 14:00"))
        XCTAssertNil(f.vm.rescheduleID)
        XCTAssertEqual(f.vm.toast?.message, "Due Tomorrow, 2:00 PM")
        XCTAssertEqual(f.vm.toast?.actionTitle, "Undo")
        f.vm.performToastAction()
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-08 14:00"))
    }

    func test_rescheduleArrowsAndReturn() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.select(id: "a")
        f.vm.handle(.reschedule)
        f.vm.handle(.down)
        XCTAssertEqual(f.vm.rescheduleIndex, 1)
        f.vm.handle(.returnKey)
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-08 18:00"))
    }

    func test_reschedulePickOpensDatePicker() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.select(id: "a")
        f.vm.handle(.reschedule)
        f.vm.handle(.digit(6))
        XCTAssertEqual(f.vm.datePickerID, "a")
        XCTAssertNil(f.vm.rescheduleID)
    }

    func test_dKeyAndDigitsPassThroughWhileTyping() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        XCTAssertFalse(f.vm.handle(.reschedule))
        XCTAssertFalse(f.vm.handle(.digit(1)))
        XCTAssertFalse(f.vm.handle(.right))
    }

    func test_presetsKeepTime_andEveningRollsOver() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08"))])
        f.vm.applyPreset(.thisWeekend, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-12 10:00"))
        f.vm.applyPreset(.nextWeek, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-14 10:00"))
        f.clock.now = T.date("2026-12-08 19:00")
        f.vm.applyPreset(.thisEvening, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-09 18:00"))
        f.clock.now = T.date("2026-12-08 10:40")
        f.vm.applyPreset(.inAnHour, id: "a")
        XCTAssertEqual(f.store.item(id: "a")?.due, T.at("2026-12-08 12:00"))
    }

    // Progress and Done today

    func test_progressAndDoneToday() {
        let f = Fixture(reminders: [
            T.item("a", "A", due: T.day("2026-12-08")),
            T.item("b", "B", due: T.day("2026-12-08")),
            T.item("c", "C", due: T.day("2026-12-08")),
        ])
        XCTAssertEqual(f.vm.progress, DayProgress(done: 0, left: 3))
        f.vm.toggleCompleted(id: "a")
        XCTAssertEqual(f.vm.progress, DayProgress(done: 1, left: 2))
        XCTAssertTrue(f.vm.doneToday.isEmpty, "still animating in the list")
        f.scheduler.runAll()
        XCTAssertEqual(f.vm.doneToday.map(\.id), ["a"])
        XCTAssertEqual(f.vm.rows.map(\.id), ["b", "c"])
        f.vm.toggleCompleted(id: "a")
        XCTAssertTrue(f.vm.doneToday.isEmpty)
        XCTAssertEqual(f.vm.progress, DayProgress(done: 0, left: 3))
    }

    func test_doneTodayIgnoresYesterday_andFiltersByListTab() {
        var old = T.item("y", "Old", due: T.day("2026-12-07"))
        old.isCompleted = true
        old.completionDate = T.date("2026-12-07 20:00")
        var college = T.item("c", "Long", list: "long")
        college.isCompleted = true
        college.completionDate = T.date("2026-12-08 08:00")
        let f = Fixture(reminders: [old, college], tabs: ["long"])
        XCTAssertEqual(f.vm.doneToday.map(\.id), ["c"])
        XCTAssertEqual(f.vm.progress.done, 1)
        f.vm.selectTab(.upcoming)
        XCTAssertTrue(f.vm.doneToday.isEmpty)
        f.vm.selectTab(.list("long"))
        XCTAssertEqual(f.vm.doneToday.map(\.id), ["c"])
    }

    func test_doneDrawerJoinsKeyboardNavigation() {
        var done = T.item("d", "Done", due: T.day("2026-12-08"))
        done.isCompleted = true
        done.completionDate = T.date("2026-12-08 09:00")
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-08")), done])
        f.vm.handle(.down)
        f.vm.handle(.down)
        XCTAssertEqual(f.vm.selectedID, "a")
        f.vm.doneOpen = true
        f.vm.handle(.down)
        XCTAssertEqual(f.vm.selectedID, "d")
        f.vm.handle(.space)
        XCTAssertEqual(f.store.item(id: "d")?.isCompleted, false)
    }

    func test_emptyTodayPointsAtTomorrow() {
        let f = Fixture(reminders: [T.item("a", "A", due: T.day("2026-12-09"))])
        XCTAssertEqual(f.vm.tomorrowCount, 1)
        f.vm.showTomorrow()
        XCTAssertEqual(f.vm.selectedTab, .upcoming)
    }

    // Notes

    func test_notesPeekWithArrows() {
        var item = T.item("a", "A", due: T.day("2026-12-08"))
        item.url = URL(string: "https://example.com")
        let f = Fixture(reminders: [item, T.item("b", "B", due: T.day("2026-12-08"))])
        f.vm.select(id: "b")
        XCTAssertTrue(f.vm.handle(.right))
        XCTAssertNil(f.vm.peekID, "no notes on b")
        f.vm.select(id: "a")
        f.vm.handle(.right)
        XCTAssertEqual(f.vm.peekID, "a")
        f.vm.handle(.left)
        XCTAssertNil(f.vm.peekID)
    }

    // Toasts and Esc

    func test_deleteAndMoveShowUndoToasts() {
        let f = Fixture(reminders: [T.item("a", "Milk", due: T.day("2026-12-08"))])
        f.vm.move(id: "a", toList: "long")
        XCTAssertEqual(f.vm.toast?.message, "Moved to Long Term")
        f.vm.deleteItem(id: "a")
        XCTAssertEqual(f.vm.toast?.message, "Deleted “Milk”")
        f.vm.performToastAction()
        XCTAssertEqual(f.store.reminders.map(\.title), ["Milk"])
        f.vm.move(id: f.store.reminders[0].id, toList: "inbox")
        f.scheduler.runAll()
        XCTAssertNil(f.vm.toast)
    }

    func test_errorToastOffersRetry() {
        let f = Fixture(reminders: [T.item("a", "Milk", due: T.day("2026-12-08"))])
        f.store.failWrites = true
        f.vm.move(id: "a", toList: "long")
        XCTAssertEqual(f.vm.toast, Toast(id: f.vm.toast!.id, message: "Couldn't save to Reminders.",
                                         actionTitle: "Retry", isError: true))
        f.store.failWrites = false
        f.vm.performToastAction()
        XCTAssertEqual(f.store.item(id: "a")?.listID, "long")
    }

    func test_escapeClosesInnerThingsFirst() {
        var hidden = 0
        var item = T.item("a", "A", due: T.day("2026-12-08"))
        item.notes = "n"
        let f = Fixture(reminders: [item])
        f.vm.onRequestHide = { hidden += 1 }
        f.vm.select(id: "a")
        f.vm.handle(.reschedule)
        f.vm.handle(.escape)
        XCTAssertNil(f.vm.rescheduleID)
        f.vm.handle(.right)
        f.vm.handle(.escape)
        XCTAssertNil(f.vm.peekID)
        XCTAssertEqual(hidden, 0)
        f.vm.requestInputFocus()
        f.vm.inputText = "draft"
        f.vm.handle(.escape)
        XCTAssertEqual(f.vm.inputText, "")
        XCTAssertEqual(hidden, 0)
        f.vm.handle(.escape)
        XCTAssertEqual(hidden, 1)
        f.vm.handle(.minimize)
        XCTAssertEqual(hidden, 2)
    }
}

// MARK: - Keys

final class RedesignKeyTests: XCTestCase {
    func key(_ code: UInt16, _ chars: String?, cmd: Bool = false, opt: Bool = false, shift: Bool = false) -> KeyCommand? {
        KeyCommand.from(keyCode: code, characters: chars, command: cmd, option: opt, shift: shift, control: false)
    }

    func test_newKeys() {
        XCTAssertEqual(key(2, "d"), .reschedule)
        XCTAssertNil(key(2, "d", shift: true))
        XCTAssertEqual(key(18, "1"), .digit(1))
        XCTAssertEqual(key(22, "6"), .digit(6))
        XCTAssertEqual(key(123, nil), .left)
        XCTAssertEqual(key(124, nil), .right)
        XCTAssertEqual(key(48, "\t"), .tab)
        XCTAssertEqual(key(46, "m", cmd: true), .minimize)
        XCTAssertEqual(key(18, "1", cmd: true), .commandDigit(1))
    }
}

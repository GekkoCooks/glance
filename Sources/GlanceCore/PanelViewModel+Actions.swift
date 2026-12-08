import Foundation

extension PanelViewModel {
    // MARK: - Completion

    public func toggleCompleted(id: String) {
        guard let current = item(id) else { return }
        setCompleted(id: id, !current.isCompleted)
    }

    public func setCompleted(id: String, _ completed: Bool) {
        guard let current = item(id), current.isCompleted != completed else { return }
        // Keep the row visible (checked) before the write so store change callbacks don't drop it.
        if completed {
            var done = current
            done.isCompleted = true
            recentlyCompleted[id] = done
        }
        do {
            try store.setCompleted(id: id, completed)
        } catch {
            if completed { recentlyCompleted[id] = nil }
            report(error) { [weak self] in self?.setCompleted(id: id, completed) }
            return
        }
        tokenCounter += 1
        let token = tokenCounter
        completionTokens[id] = token
        if completed {
            // Long enough for the check animation, then the row collapses into Done today.
            scheduler.after(1.2) { [weak self] in
                guard let self, self.completionTokens[id] == token else { return }
                self.recentlyCompleted[id] = nil
                self.completionTokens[id] = nil
                if self.selectedID == id { self.selectedID = nil }
            }
        } else {
            recentlyCompleted[id] = nil
        }
        registerUndo(completed ? "Complete" : "Mark Incomplete") { $0.setCompleted(id: id, !completed) }
    }

    // MARK: - Selection & editing

    public func select(id: String) {
        if let editing = editingID, editing != id { commitEdit() }
        selectedID = id
        focus = .list
        focusRequest += 1
    }

    public func beginEdit(id: String) {
        guard let current = item(id), !current.isCompleted else { return }
        selectedID = id
        editingID = id
        editText = current.title
        focus = .editing
        focusRequest += 1
    }

    /// Saves the edit field. A date phrase that is new to the title changes the due date; a phrase the
    /// title already contained ("sat exam") stays part of the name. `verbatim` (⌥Return) skips parsing.
    /// If saving fails, the edit stays open with the typed text.
    public func commitEdit(verbatim: Bool = false) {
        guard let id = editingID else { return }
        guard let current = item(id), !current.isCompleted else { endEdit(); return }
        let text = editText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text == current.title { endEdit(); return }
        let now = clock()
        // #list and ! tokens first (they apply even with ⌥Return), then dates.
        let tokens = inputParser.parse(text, now: now, lists: store.lists, verbatim: true)
        let hasTokens = tokens.listID != nil || tokens.priority != 0
        var newTitle = hasTokens ? (tokens.title.isEmpty ? current.title : tokens.title) : text
        var newDue: DueDate?
        if !verbatim {
            let parsed = parser.parse(newTitle, now: now)
            let original = parser.parse(current.title, now: now)
            if let due = parsed.due, due != original.due {
                newTitle = parsed.title.isEmpty ? current.title : parsed.title
                newDue = due
            }
        }
        let renaming = newTitle != current.title
        let redating = newDue != nil && newDue != current.due
        let newList = tokens.listID.flatMap { $0 == current.listID ? nil : $0 }
        let newPriority = tokens.priority != 0 && tokens.priority != current.priority ? tokens.priority : nil
        let changes = [renaming, redating, newList != nil, newPriority != nil].filter { $0 }.count
        let grouped = changes > 1
        if grouped { undoManager.beginUndoGrouping() }
        var ok = true
        if renaming { ok = rename(id: id, to: newTitle) }
        if ok, redating { ok = setDue(id: id, newDue) }
        if ok, let newPriority { ok = setPriority(id: id, newPriority) }
        if ok, let newList { ok = move(id: id, toList: newList) }
        if grouped {
            undoManager.setActionName("Edit")
            undoManager.endUndoGrouping()
        }
        if ok { endEdit() }
    }

    /// Called by the view when a text field gains keyboard focus by mouse click.
    public func textFieldFocused(_ field: PanelFocus?) {
        switch field {
        case .input?:
            if focus == .input && editingID == nil { return }
            if editingID != nil { commitEdit() }
            selectedID = nil
            requestInputFocus()
        case .editing?:
            if editingID != nil { focus = .editing }
        default:
            break
        }
    }

    public func cancelEdit() {
        endEdit()
    }

    @discardableResult
    public func rename(id: String, to title: String) -> Bool {
        guard let current = item(id) else { return false }
        guard current.title != title else { return true }
        let old = current.title
        return perform("Rename", { try self.store.rename(id: id, to: title) }, undo: { $0.rename(id: id, to: old) })
    }

    @discardableResult
    public func setPriority(id: String, _ priority: Int) -> Bool {
        guard let current = item(id) else { return false }
        guard current.priority != priority else { return true }
        let old = current.priority
        return perform("Change Priority", { try self.store.setPriority(id: id, priority) },
                       undo: { $0.setPriority(id: id, old) },
                       retry: { [weak self] in self?.setPriority(id: id, priority) })
    }

    // MARK: - Dates

    /// `announce` shows a toast with Undo (used by the reschedule strip, presets and the date picker).
    @discardableResult
    public func setDue(id: String, _ due: DueDate?, announce: Bool = false) -> Bool {
        guard let current = item(id) else { return false }
        guard current.due != due else { return true }
        let old = current.due
        let message = due.map { "Due " + formatter.label($0, now: clock(), alwaysShowDay: true) } ?? "Date removed"
        return perform("Change Date", { try self.store.setDue(id: id, due) }, undo: { $0.setDue(id: id, old) },
                       announce: announce ? message : nil,
                       retry: { [weak self] in self?.setDue(id: id, due, announce: announce) })
    }

    public func applyPreset(_ preset: DuePreset, id: String) {
        setDue(id: id, due(for: preset, current: item(id)?.due, now: clock()), announce: true)
    }

    public func setCustomDue(id: String, date: Date, includeTime: Bool) {
        let due: DueDate
        if includeTime {
            let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            due = DueDate(date: calendar.date(from: c)!, hasTime: true)
        } else {
            due = .day(date, calendar: calendar)
        }
        datePickerID = nil
        setDue(id: id, due, announce: true)
    }

    /// Initial value for the date picker when a reminder has no due date: the next whole hour.
    public var defaultPickerDate: Date {
        calendar.dateInterval(of: .hour, for: clock())!.end
    }

    // MARK: - Move & delete

    @discardableResult
    public func move(id: String, toList listID: String) -> Bool {
        guard let current = item(id) else { return false }
        guard current.listID != listID else { return true }
        let old = current.listID
        return perform("Move", { try self.store.move(id: id, toList: listID) }, undo: { $0.move(id: id, toList: old) },
                       announce: "Moved to \(listTitle(listID))",
                       retry: { [weak self] in self?.move(id: id, toList: listID) })
    }

    public func deleteItem(id: String, announce: Bool = true) {
        guard let snapshot = item(id) else { return }
        do {
            try store.delete(id: id)
        } catch {
            report(error) { [weak self] in self?.deleteItem(id: id, announce: announce) }
            return
        }
        recentlyCompleted[id] = nil
        completionTokens[id] = nil
        if selectedID == id { selectedID = nil }
        if rescheduleID == id { rescheduleID = nil }
        if peekID == id { peekID = nil }
        registerUndo("Delete") { $0.restore(snapshot) }
        if announce {
            showToast("Deleted “\(snapshot.title)”", action: "Undo") { [weak self] in self?.undo() }
        }
    }

    /// Undo of a delete: recreate with the same title, list and due date (it gets a new id).
    func restore(_ snapshot: ReminderItem) {
        do {
            let item = try store.add(title: snapshot.title, listID: snapshot.listID, due: snapshot.due,
                                     priority: snapshot.priority)
            if snapshot.isCompleted { try store.setCompleted(id: item.id, true) }
            registerUndo("Delete") { $0.deleteItem(id: item.id) }
        } catch {
            report(error)
        }
    }

    // MARK: - Undo

    public func undo() {
        if undoManager.canUndo { undoManager.undo() }
    }

    public func redo() {
        if undoManager.canRedo { undoManager.redo() }
    }

    @discardableResult
    func perform(_ name: String, _ write: () throws -> Void, undo: @escaping (PanelViewModel) -> Void,
                 announce: String? = nil, retry: (() -> Void)? = nil) -> Bool {
        do {
            try write()
            registerUndo(name, undo)
            if let announce { showToast(announce, action: "Undo") { [weak self] in self?.undo() } }
            return true
        } catch {
            report(error, retry: retry)
            return false
        }
    }
}

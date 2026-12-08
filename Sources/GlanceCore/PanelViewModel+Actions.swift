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
            report(error)
            return
        }
        tokenCounter += 1
        let token = tokenCounter
        completionTokens[id] = token
        if completed {
            scheduler.after(2) { [weak self] in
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

    /// Saves the edit field. A date phrase in it changes the due date; with no phrase the due date is kept.
    public func commitEdit() {
        guard let id = editingID else { return }
        defer { endEdit() }
        guard let current = item(id), !current.isCompleted else { return }
        let parsed = parser.parse(editText, now: clock())
        let newTitle = parsed.title.isEmpty ? current.title : parsed.title
        let renaming = newTitle != current.title
        let redating = parsed.due != nil && parsed.due != current.due
        let grouped = renaming && redating
        if grouped { undoManager.beginUndoGrouping() }
        if renaming { rename(id: id, to: newTitle) }
        if redating { setDue(id: id, parsed.due) }
        if grouped {
            undoManager.setActionName("Edit")
            undoManager.endUndoGrouping()
        }
    }

    public func cancelEdit() {
        endEdit()
    }

    public func rename(id: String, to title: String) {
        guard let current = item(id), current.title != title else { return }
        let old = current.title
        perform("Rename", { try self.store.rename(id: id, to: title) }, undo: { $0.rename(id: id, to: old) })
    }

    // MARK: - Dates

    public func setDue(id: String, _ due: DueDate?) {
        guard let current = item(id), current.due != due else { return }
        let old = current.due
        perform("Change Date", { try self.store.setDue(id: id, due) }, undo: { $0.setDue(id: id, old) })
    }

    public func applyPreset(_ preset: DuePreset, id: String) {
        let now = clock()
        switch preset {
        case .today: setDue(id: id, .day(now, calendar: calendar))
        case .tomorrow: setDue(id: id, .day(calendar.date(byAdding: .day, value: 1, to: now)!, calendar: calendar))
        case .nextWeek: setDue(id: id, parser.parse("next week", now: now).due)
        case .none: setDue(id: id, nil)
        }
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
        setDue(id: id, due)
    }

    /// Initial value for the date picker when a reminder has no due date: the next whole hour.
    public var defaultPickerDate: Date {
        calendar.dateInterval(of: .hour, for: clock())!.end
    }

    // MARK: - Move & delete

    public func move(id: String, toList listID: String) {
        guard let current = item(id), current.listID != listID else { return }
        let old = current.listID
        perform("Move", { try self.store.move(id: id, toList: listID) }, undo: { $0.move(id: id, toList: old) })
    }

    public func deleteItem(id: String) {
        guard let snapshot = item(id) else { return }
        do { try store.delete(id: id) } catch { report(error); return }
        recentlyCompleted[id] = nil
        completionTokens[id] = nil
        if selectedID == id { selectedID = nil }
        registerUndo("Delete") { $0.restore(snapshot) }
    }

    /// Undo of a delete: recreate with the same title, list and due date (it gets a new id).
    func restore(_ snapshot: ReminderItem) {
        do {
            let item = try store.add(title: snapshot.title, listID: snapshot.listID, due: snapshot.due)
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

    func perform(_ name: String, _ write: () throws -> Void, undo: @escaping (PanelViewModel) -> Void) {
        do {
            try write()
            registerUndo(name, undo)
        } catch {
            report(error)
        }
    }
}

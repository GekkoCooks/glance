import Foundation

extension PanelViewModel {
    /// Returns true if the command was handled (the key event should be swallowed).
    @discardableResult
    public func handle(_ command: KeyCommand) -> Bool {
        if rescheduleID != nil, let handled = handleReschedule(command) { return handled }
        switch command {
        case .escape:
            // Close the innermost thing first; tuck the panel away last.
            if datePickerID != nil {
                datePickerID = nil
            } else if peekID != nil {
                peekID = nil
            } else if editingID != nil {
                cancelEdit()
            } else if focus == .input, !inputText.isEmpty {
                inputText = ""
            } else {
                onRequestHide?()
            }
            return true

        case .minimize:
            onRequestHide?()
            return true

        case .reschedule:
            guard focus == .list, let id = selectedID, item(id)?.isCompleted == false else { return false }
            openReschedule(id: id)
            return true

        case .digit:
            return false

        case .right:
            guard focus == .list else { return false }
            if let id = selectedID, item(id)?.hasNotes == true { peekID = id }
            return true

        case .left:
            guard focus == .list else { return false }
            peekID = nil
            return true

        case .tab:
            guard focus != .list else { return false }
            return completeListSuggestion()

        case .commandDigit(let n):
            let all = tabs
            if n >= 1, n <= all.count { selectTab(all[n - 1].tab) }
            return true

        case .undo:
            guard canUseActionUndo else { return false }
            undo()
            return true

        case .redo:
            guard canUseActionUndo else { return false }
            redo()
            return true

        case .down:
            switch focus {
            case .input:
                guard let first = navigableIDs.first else { return true }
                selectedID = first
                focus = .list
                focusRequest += 1
                return true
            case .list:
                moveSelection(by: 1)
                return true
            case .editing:
                return false
            }

        case .up:
            guard focus == .list else { return false }
            let ids = navigableIDs
            if let id = selectedID, let i = ids.firstIndex(of: id), i > 0 {
                selectedID = ids[i - 1]
            } else {
                selectedID = nil
                requestInputFocus()
            }
            return true

        case .space:
            guard focus == .list else { return false }
            if let id = selectedID { toggleCompleted(id: id) }
            return true

        case .returnKey:
            switch focus {
            case .input: submitInput()
            case .list: if let id = selectedID { beginEdit(id: id) }
            case .editing: commitEdit()
            }
            return true

        case .optionReturn:
            switch focus {
            case .input: submitInput(verbatim: true)
            case .editing: commitEdit(verbatim: true)
            case .list: return false
            }
            return true

        case .commandDelete:
            guard focus == .list, let id = selectedID else { return false }
            let index = navigableIDs.firstIndex(of: id) ?? 0
            deleteItem(id: id)
            let after = navigableIDs
            if after.isEmpty {
                selectedID = nil
                requestInputFocus()
            } else {
                selectedID = after[min(index, after.count - 1)]
            }
            return true
        }
    }

    /// ⌘Z undoes panel actions unless the user is typing text (then the text field handles it).
    var canUseActionUndo: Bool {
        focus == .list || (focus == .input && inputText.isEmpty)
    }

    /// Keys while the reschedule strip is open. Nil means "not handled here; carry on as usual".
    private func handleReschedule(_ command: KeyCommand) -> Bool? {
        let count = 6
        switch command {
        case .escape:
            closeReschedule()
        case .digit(let n):
            if n <= count { chooseReschedule(n - 1) }
        case .down, .right:
            rescheduleIndex = min(count - 1, rescheduleIndex + 1)
        case .up, .left:
            rescheduleIndex = max(0, rescheduleIndex - 1)
        case .returnKey, .space:
            chooseReschedule(rescheduleIndex)
        case .reschedule:
            closeReschedule()
        default:
            closeReschedule()
            return nil
        }
        return true
    }

    func moveSelection(by delta: Int) {
        let ids = navigableIDs
        guard !ids.isEmpty else { return }
        guard let id = selectedID, let i = ids.firstIndex(of: id) else {
            selectedID = ids.first
            return
        }
        selectedID = ids[max(0, min(ids.count - 1, i + delta))]
    }
}

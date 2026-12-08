import Foundation

extension PanelViewModel {
    /// Returns true if the command was handled (the key event should be swallowed).
    @discardableResult
    public func handle(_ command: KeyCommand) -> Bool {
        switch command {
        case .escape:
            if editingID != nil {
                cancelEdit()
            } else {
                onRequestHide?()
            }
            return true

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
                guard let first = rows.first else { return true }
                selectedID = first.id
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
            let ids = rows.map(\.id)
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
            let index = rows.map(\.id).firstIndex(of: id) ?? 0
            deleteItem(id: id)
            let after = rows.map(\.id)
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

    func moveSelection(by delta: Int) {
        let ids = rows.map(\.id)
        guard !ids.isEmpty else { return }
        guard let id = selectedID, let i = ids.firstIndex(of: id) else {
            selectedID = ids.first
            return
        }
        selectedID = ids[max(0, min(ids.count - 1, i + delta))]
    }
}

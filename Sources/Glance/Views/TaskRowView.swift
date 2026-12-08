import GlanceCore
import SwiftUI

struct TaskRowView: View {
    @ObservedObject var vm: PanelViewModel
    let row: TaskRow
    var field: FocusState<PanelView.Field?>.Binding
    /// Rows in Done today: no rescheduling, notes or editing.
    var isStatic = false
    @State private var hovering = false
    @Environment(\.controlActiveState) private var activeState

    private var isSelected: Bool { vm.selectedID == row.id }
    private var isEditing: Bool { vm.editingID == row.id }
    private var isRescheduling: Bool { vm.rescheduleID == row.id }
    private var listColor: Color { Color(hex: row.listColorHex) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 9) {
                CheckButton(color: listColor, isOn: row.isCompleted) { vm.toggleCompleted(id: row.id) }
                    .padding(.top, -4)
                    .padding(.horizontal, -4)
                title
                Spacer(minLength: 4)
                meta
            }
            if vm.peekID == row.id, !isStatic {
                NotesPeek(item: row.item)
                    .padding(.leading, 29)
                    .padding(.top, 5)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if isRescheduling {
                RescheduleStrip(vm: vm, id: row.id)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(background))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(stroke, lineWidth: 1))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { if !isStatic { vm.beginEdit(id: row.id) } }
        .onTapGesture { vm.select(id: row.id) }
        .contextMenu { TaskContextMenu(vm: vm, row: row) }
        .popover(isPresented: Binding(
            get: { vm.datePickerID == row.id },
            set: { if !$0 { vm.datePickerID = nil } }
        )) {
            DueDatePicker(vm: vm, item: row.item)
        }
        .animation(.easeOut(duration: 0.2), value: isRescheduling)
        .animation(.easeOut(duration: 0.2), value: vm.peekID == row.id)
    }

    private var background: Color {
        if isEditing { return Theme.fieldFocus }
        if isSelected {
            return vm.focus == .list && activeState == .key ? Theme.accentSoft : Theme.fill2
        }
        return hovering ? Theme.fill : .clear
    }

    private var stroke: Color {
        if isEditing { return Theme.accentLine }
        if isSelected, vm.focus == .list, activeState == .key { return Theme.accentLine }
        return .clear
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if let mark = row.priorityMark, !row.isCompleted {
                Text(mark)
                    .font(Theme.rounded(12.5, .bold))
                    .kerning(-0.5)
                    .foregroundStyle(Theme.ember)
                    .help("\(Priority.name(row.item.priority) ?? "") priority")
            }
            if isEditing {
                TextField("", text: $vm.editText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused(field, equals: .edit)
            } else {
                Text(row.item.title)
                    .font(.system(size: 13))
                    .strikethrough(row.isCompleted, color: Theme.label3)
                    .foregroundStyle(row.isCompleted ? AnyShapeStyle(Theme.label3) : AnyShapeStyle(.primary))
                    .lineLimit(2)
                    .animation(.easeOut(duration: 0.25), value: row.isCompleted)
            }
            if row.hasNotes, !isStatic, !isEditing {
                Button { vm.togglePeek(id: row.id) } label: {
                    Image(systemName: row.item.notes?.isEmpty == false ? "text.alignleft" : "link")
                        .font(.system(size: 9.5, weight: .semibold))
                        .frame(width: 16, height: 16)
                        .foregroundStyle(vm.peekID == row.id ? AnyShapeStyle(Theme.accentInk) : AnyShapeStyle(Theme.label3))
                        .background(RoundedRectangle(cornerRadius: 4).fill(vm.peekID == row.id ? Theme.accentSoft : .clear))
                }
                .buttonStyle(.plain)
                .help("Notes (→)")
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
            }
        }
        .padding(.top, 1)
    }

    private var meta: some View {
        HStack(spacing: 3) {
            if !isStatic {
                if row.item.isRecurring {
                    Image(systemName: "repeat").font(.system(size: 9, weight: .semibold))
                }
                if let label = row.label {
                    Text(label)
                }
                if !row.isCompleted, hovering || isSelected || isRescheduling {
                    Button {
                        isRescheduling ? vm.closeReschedule() : vm.openReschedule(id: row.id)
                    } label: {
                        Image(systemName: "clock")
                            .font(.system(size: 11))
                            .frame(width: 20, height: 18)
                            .foregroundStyle(isRescheduling ? AnyShapeStyle(Theme.accentInk) : AnyShapeStyle(.secondary))
                            .background(RoundedRectangle(cornerRadius: 5).fill(isRescheduling ? Theme.accentSoft : .clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Reschedule (D)")
                }
            }
        }
        .font(Theme.rounded(11.5))
        .monospacedDigit()
        .foregroundStyle(row.isOverdue ? AnyShapeStyle(Theme.ember) : AnyShapeStyle(.secondary))
        .lineLimit(1)
        .frame(minHeight: 18)
    }
}

/// A ring in the list's color. Checking it fills the ring, draws the tick and pops.
struct CheckButton: View {
    let color: Color
    let isOn: Bool
    let action: () -> Void
    @State private var hovering = false
    @State private var pop = false
    @State private var burst = false
    @State private var showBurst = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                if showBurst {
                    ForEach(0..<7, id: \.self) { i in
                        let angle = Double(i) / 7 * 2 * .pi
                        Circle()
                            .fill(color)
                            .frame(width: 4, height: 4)
                            .offset(x: burst ? cos(angle) * 15 : 0, y: burst ? sin(angle) * 15 : 0)
                            .opacity(burst ? 0 : 0.9)
                    }
                }
                Circle().fill(isOn ? color : .clear)
                Circle().stroke(color.opacity(0.9), lineWidth: hovering && !isOn ? 2.1 : 1.6)
                Tick()
                    .trim(from: 0, to: isOn || hovering ? 1 : 0)
                    .stroke(isOn ? Color.white : color.opacity(0.45),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            .frame(width: 20, height: 20)
            .scaleEffect(pop ? 1.18 : 1)
            .frame(width: 28, height: 28)
            .contentShape(Circle())
            .animation(.easeOut(duration: 0.25), value: isOn)
            .animation(.easeOut(duration: 0.15), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(isOn ? "Mark as not done" : "Mark as done")
        .onChange(of: isOn) { _, on in
            guard on, !reduceMotion else { return }
            showBurst = true
            burst = false
            withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) { pop = true }
            withAnimation(.easeOut(duration: 0.5)) { burst = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { pop = false }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { showBurst = false }
        }
    }
}

private struct Tick: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let s = rect.width / 20
        p.move(to: CGPoint(x: 6 * s, y: 10.5 * s))
        p.addLine(to: CGPoint(x: 9 * s, y: 13.5 * s))
        p.addLine(to: CGPoint(x: 14.5 * s, y: 7.5 * s))
        return p
    }
}

/// Six ways to move a task's date, chosen with 1–6, the arrows and Return, or a click.
private struct RescheduleStrip: View {
    @ObservedObject var vm: PanelViewModel
    let id: String

    var body: some View {
        let options = vm.rescheduleOptions(for: id)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                Button { vm.chooseReschedule(index) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        // The key number goes first when space is short; the keys work either way.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                optionTitle(option.title)
                                Spacer(minLength: 0)
                                Text("\(index + 1)")
                                    .font(Theme.rounded(9.5, .semibold))
                                    .foregroundStyle(Theme.label3)
                            }
                            optionTitle(option.title)
                        }
                        Text(option.detail)
                            .font(Theme.rounded(10.5))
                            .foregroundStyle(Theme.label3)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(Theme.chipOn)
                            .shadow(color: .black.opacity(0.12), radius: 1.5, y: 0.5)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 7)
                        .stroke(index == vm.rescheduleIndex ? Theme.accent : .clear, lineWidth: 1.5))
                    .contentShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("\(option.title) (\(index + 1))")
            }
        }
    }

    private func optionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.primary)
            .fixedSize()
    }
}

/// Read-only notes and link from Reminders.
private struct NotesPeek: View {
    let item: ReminderItem

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let notes = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let url = item.url {
                Link(destination: url) {
                    Label(url.host() ?? url.absoluteString, systemImage: "link")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.accentInk)
                }
                .buttonStyle(.plain)
            }
            if item.isRecurring {
                Text("Repeats. Edit the schedule in Reminders.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.label3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.fill))
    }
}

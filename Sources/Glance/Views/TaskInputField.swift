import GlanceCore
import SwiftUI

/// The add field: shows where a task will land and what the text was understood as.
struct TaskInputField: View {
    @ObservedObject var vm: PanelViewModel
    var field: FocusState<PanelView.Field?>.Binding

    private var focused: Bool { field.wrappedValue == .input }
    private var hasText: Bool { !vm.inputText.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(hasText ? Theme.accent : .clear)
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(hasText ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                }
                .frame(width: 16, height: 16)
                .scaleEffect(hasText ? 1.06 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: hasText)

                TextField(vm.inputPlaceholder, text: $vm.inputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused(field, equals: .input)
                    .disabled(!vm.currentListIsWritable)

                if hasText {
                    Text("↵")
                        .font(Theme.rounded(11, .semibold))
                        .foregroundStyle(Theme.label3)
                        .padding(.horizontal, 4)
                        .frame(height: 16)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Theme.fill))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 9).fill(focused ? Theme.fieldFocus : Theme.fill))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(focused ? Theme.accentLine : .clear, lineWidth: 1))
            .background(RoundedRectangle(cornerRadius: 11).stroke(focused ? Theme.accentSoft : .clear, lineWidth: 3).padding(-2))
            .animation(.easeOut(duration: 0.15), value: focused)

            if focused, !vm.listSuggestions.isEmpty {
                ListSuggestions(vm: vm)
            } else if let chips = vm.inputChips {
                ChipsRow(chips: chips)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeOut(duration: 0.18), value: vm.inputChips == nil)
    }
}

private struct ChipsRow: View {
    let chips: InputChips

    var body: some View {
        FlowLayout(spacing: 4) {
            if let due = chips.dueLabel {
                Chip(systemImage: "calendar", text: due,
                     background: chips.dueIsParsed ? Theme.accentSoft : Theme.fill,
                     foreground: chips.dueIsParsed ? Theme.accentInk : .secondary)
            }
            if let unknown = chips.unknownList {
                Chip(systemImage: "exclamationmark.triangle", text: "No list “\(unknown)”",
                     background: .clear, foreground: Theme.ember, outline: Theme.emberSoft)
            }
            let listColor = Color(hex: chips.listColorHex)
            Chip(dot: listColor, text: chips.listTitle,
                 background: chips.listIsParsed ? listColor.opacity(0.16) : Theme.fill,
                 foreground: chips.listIsParsed ? listColor : .secondary)
            if let mark = Priority.mark(chips.priority), let name = Priority.name(chips.priority) {
                Chip(text: "\(mark) \(name)", background: Theme.emberSoft, foreground: Theme.ember, rounded: true)
            }
            if chips.showsSkipHint {
                Text("⌥↵ skips dates")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.label3)
                    .lineLimit(1)
                    .frame(height: 20)
                    .padding(.leading, 2)
            }
        }
        .padding(.top, 6)
        .padding(.leading, 2)
    }
}

private struct Chip: View {
    var systemImage: String?
    var dot: Color?
    let text: String
    let background: Color
    let foreground: Color
    var outline: Color = .clear
    var rounded = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).font(.system(size: 9.5)) }
            if let dot { Circle().fill(dot).frame(width: 6, height: 6) }
            Text(text)
                .font(rounded ? Theme.rounded(11, .semibold) : .system(size: 11, weight: .medium))
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(foreground)
        .padding(.horizontal, 7)
        .frame(height: 20)
        .background(RoundedRectangle(cornerRadius: 6).fill(background))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(outline, lineWidth: 1))
    }
}

/// Lists matching a trailing `#partial`. Tab picks the first; click picks any.
private struct ListSuggestions: View {
    @ObservedObject var vm: PanelViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(vm.listSuggestions.enumerated()), id: \.element.id) { index, list in
                Button { vm.completeListSuggestion(list) } label: {
                    HStack(spacing: 7) {
                        Circle().fill(Color(hex: list.colorHex)).frame(width: 7, height: 7)
                        Text(list.title).font(.system(size: 12.5))
                        Spacer(minLength: 8)
                        Text(index == 0 ? "Tab" : "#" + InputParser.slug(list.title))
                            .font(.system(size: 11))
                            .opacity(0.7)
                    }
                    .foregroundStyle(index == 0 ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(index == 0 ? Theme.accent : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 9).fill(Theme.chipOn).shadow(color: .black.opacity(0.15), radius: 6, y: 3))
        .padding(.top, 5)
        .padding(.leading, 24)
        .frame(maxWidth: 240, alignment: .leading)
    }
}

/// Lays children out left to right, wrapping onto new lines when the row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, point) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (positions: [CGPoint], size: CGSize) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return (positions, CGSize(width: maxX, height: y + lineHeight))
    }
}

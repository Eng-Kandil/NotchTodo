import SwiftUI

/// Everything below the header: add field, list, settings row.
struct TaskPanel: View {
    let model: IslandModel
    private var store: TaskStore { model.store }
    @State private var showsThemes = false

    var body: some View {
        VStack(spacing: 8) {
            NewTaskField(model: model)
            if store.items.isEmpty {
                Text("Nothing to do. Add your first task above.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 14)
            } else {
                TaskList(store: store)
            }
            if let message = store.errorMessage ?? model.loginItem.errorMessage {
                Text(message).font(.system(size: 11)).foregroundStyle(.orange)
            }
            if showsThemes {
                ThemePicker(themes: model.themes).transition(.opacity)
            }
            SettingsRow(loginItem: model.loginItem, showsThemes: $showsThemes)
        }
        .onChange(of: model.isExpanded) { if !model.isExpanded { showsThemes = false } }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

/// The real text field ignores clicks until the panel owns the keyboard, because a click
/// must first ask the controller for focus.
private struct NewTaskField: View {
    @Bindable var model: IslandModel
    @FocusState private var focused: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Add a task", text: $model.draft)
                .textFieldStyle(.plain)
                .focused($focused)
                .allowsHitTesting(model.isTyping)
                .onSubmit(submit)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(theme.ink.opacity(model.isTyping ? 0.16 : 0.1), in: .rect(cornerRadius: 11, style: .continuous))
        .contentShape(.rect)
        .onTapGesture { if !model.isTyping { model.beginTyping() } }
        .accessibilityAction { model.beginTyping() }
        .onChange(of: model.isTyping) { focused = model.isTyping }
    }

    private func submit() {
        withAnimation(.smooth(duration: 0.25)) {
            if model.store.add(model.draft) { model.draft = "" }
        }
        focused = true // stay ready for the next task
    }
}

private struct TaskList: View {
    let store: TaskStore
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(store.sorted) { item in
                    TaskRow(item: item,
                            toggle: { animate { store.toggle(item.id) } },
                            delete: { animate { store.delete(item.id) } })
                        .transition(.opacity)
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(contentHeight, 290)) // grow with the list, then scroll
    }

    private func animate(_ change: () -> Void) { withAnimation(.smooth(duration: 0.25), change) }
}

private struct TaskRow: View {
    let item: TodoItem
    let toggle: () -> Void
    let delete: () -> Void
    @State private var hovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 2) {
            Button(action: toggle) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15))
                        .foregroundStyle(item.isDone ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.secondary))
                        .contentTransition(.symbolEffect(.replace))
                    Text(item.title)
                        .font(.system(size: 13))
                        .strikethrough(item.isDone)
                        .foregroundStyle(item.isDone ? .secondary : .primary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.leading, 6)
                .padding(.vertical, 7)
                .contentShape(.rect)
            }
            .accessibilityLabel(item.title)
            .accessibilityValue(item.isDone ? "Done" : "Not done")

            Button(action: delete) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.ink.opacity(hovering ? 0.85 : 0.35))
                    .frame(width: 28, height: 28)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Delete \(item.title)")
        }
        .buttonStyle(.plain)
        .frame(minHeight: 34)
        .background(theme.ink.opacity(hovering ? 0.08 : 0), in: .rect(cornerRadius: 9, style: .continuous))
        .onHover { hovering = $0 }
    }
}

private struct SettingsRow: View {
    let loginItem: LoginItem
    @Binding var showsThemes: Bool

    var body: some View {
        HStack {
            Toggle("Open at login", isOn: Binding(get: { loginItem.isOn }, set: { loginItem.set($0) }))
                .toggleStyle(PlainCheckbox())
            if loginItem.needsApproval {
                Button("Allow in Settings…") { loginItem.openSettings() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
            }
            Spacer()
            Button {
                withAnimation(.smooth(duration: 0.25)) { showsThemes.toggle() }
            } label: {
                Image(systemName: showsThemes ? "paintpalette.fill" : "paintpalette")
                    .font(.system(size: 13))
                    .frame(width: 28, height: 26)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Themes")
            .accessibilityLabel("Themes")
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .padding(6)
                .contentShape(.rect)
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.leading, 8)
        .padding(.trailing, 4)
    }
}

/// The system checkbox is nearly invisible on black when the app isn't active.
private struct PlainCheckbox: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 13))
                configuration.label
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

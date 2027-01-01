import SwiftUI

/// Draws the black shape. One header row is shared by both states, so the icon and
/// count glide outwards instead of being swapped.
struct IslandView: View {
    let model: IslandModel

    var body: some View {
        let g = model.geometry
        let open = model.isExpanded
        let theme = model.themes.current
        let shape = NotchShape(flare: g.hasNotch ? (open ? 10 : 6) : 0,
                               topRadius: open ? 24 : 13,
                               bottomRadius: open ? 24 : (g.hasNotch ? 10 : 13))

        VStack(spacing: 0) {
            HeaderView(model: model)
                .frame(height: model.headerHeight)
                .foregroundStyle(theme.ink)
                .fontDesign(theme.fontDesign)
            TaskPanel(model: model)
                .frame(width: IslandModel.expandedWidth)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { height in
                    withAnimation(.smooth(duration: 0.25)) { model.contentHeight = height }
                }
                .foregroundStyle(theme.foreground)
                .fontDesign(theme.fontDesign)
                .tint(theme.accent)
                .opacity(open ? 1 : 0)
                .blur(radius: open ? 0 : 6)
                .allowsHitTesting(open)
                .accessibilityHidden(!open)
        }
        .frame(width: model.size.width, height: model.size.height, alignment: .top)
        .clipShape(shape) // content is revealed as the shape grows
        .background {
            ThemeBackground(theme: theme, shape: shape)
                .shadow(color: .black.opacity(open && theme != .glass ? 0.35 : 0), radius: 14, y: 6)
        }
        .padding(.top, g.topInset)
        .offset(y: model.isTucked && !open ? -(model.size.height + g.topInset + 2) : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, theme.colorScheme)
        .environment(\.theme, theme)
    }
}

private struct HeaderView: View {
    let model: IslandModel

    var body: some View {
        HStack(spacing: 6) {
            // Drawn as text: as a plain Image this symbol stayed white on Retina displays.
            Text(Image(systemName: "checklist"))
                .accessibilityHidden(true)
            if model.isExpanded { Text("Tasks").transition(.opacity) }
            Spacer(minLength: 0)
            if model.store.remaining == 0 {
                Image(systemName: "checkmark").accessibilityLabel("All tasks done")
            } else {
                Text("\(model.store.remaining)")
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(model.store.remaining)))
                    .accessibilityLabel("\(model.store.remaining) tasks remaining")
            }
        }
        .font(.system(size: 12, weight: .semibold, design: model.themes.current == .terminal ? .monospaced : .rounded))
        .padding(.horizontal, model.isExpanded ? 20 : 12)
    }
}

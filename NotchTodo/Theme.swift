import Observation
import SwiftUI

/// The available looks. To add one: add a case, then fill in each `switch` below.
/// The compiler points out any you miss.
enum Theme: String, CaseIterable, Identifiable {
    case classic, glass, aurora, paper, terminal

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classic: "Classic"
        case .glass: "Liquid Glass"
        case .aurora: "Aurora"
        case .paper: "Paper"
        case .terminal: "Terminal"
        }
    }

    var colorScheme: ColorScheme { self == .paper ? .light : .dark }

    /// Text and icons. `.secondary` text is derived from this automatically.
    var foreground: AnyShapeStyle {
        switch self {
        case .classic: AnyShapeStyle(.primary)
        default: AnyShapeStyle(ink)
        }
    }

    /// Base colour for text, field backgrounds and hover highlights.
    var ink: Color {
        switch self {
        case .classic, .glass, .aurora: .white
        case .paper: Color(red: 0.17, green: 0.15, blue: 0.13)
        case .terminal: Color(red: 0.45, green: 0.95, blue: 0.55)
        }
    }

    /// Finished checkmarks and the text cursor.
    var accent: Color {
        switch self {
        case .classic: .green
        case .glass: Color(red: 0.55, green: 0.85, blue: 1)
        case .aurora: Color(red: 0.45, green: 0.95, blue: 0.8)
        case .paper: Color(red: 0.78, green: 0.33, blue: 0.16)
        case .terminal: Color(red: 0.45, green: 0.95, blue: 0.55)
        }
    }

    /// `nil` keeps the system font.
    var fontDesign: Font.Design? { self == .terminal ? .monospaced : nil }

    /// Solid fill. Liquid Glass is drawn by `ThemeBackground`; here it's only the swatch.
    var fill: AnyShapeStyle {
        switch self {
        case .classic: AnyShapeStyle(.black)
        case .glass: AnyShapeStyle(LinearGradient(
            colors: [.white.opacity(0.75), Color(red: 0.5, green: 0.72, blue: 0.9).opacity(0.45), .white.opacity(0.25)],
            startPoint: .topLeading, endPoint: .bottomTrailing))
        case .aurora: AnyShapeStyle(LinearGradient(
            colors: [Color(red: 0.16, green: 0.12, blue: 0.38), Color(red: 0.07, green: 0.24, blue: 0.40),
                     Color(red: 0.03, green: 0.33, blue: 0.34)],
            startPoint: .topLeading, endPoint: .bottomTrailing))
        case .paper: AnyShapeStyle(Color(red: 0.98, green: 0.96, blue: 0.92))
        case .terminal: AnyShapeStyle(Color(red: 0.02, green: 0.06, blue: 0.035))
        }
    }
}

extension EnvironmentValues {
    /// Like React context: set once in `IslandView`, readable by every view below it.
    @Entry var theme: Theme = .classic
}

/// The chosen theme, shared by all displays and remembered between launches.
@Observable
final class ThemeStore {
    private(set) var current: Theme
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        current = defaults.string(forKey: "theme").flatMap(Theme.init) ?? .classic
    }

    func select(_ theme: Theme) {
        current = theme
        defaults.set(theme.rawValue, forKey: "theme")
    }
}

/// The island's surface. It is the same collapsed or open, with or without a notch:
/// the theme fills the area around the camera, and only the hardware itself stays black.
struct ThemeBackground: View {
    let theme: Theme
    let shape: NotchShape

    var body: some View {
        ZStack {
            surface
            if theme != .classic {
                shape.stroke(theme.ink.opacity(0.14), lineWidth: 1) // edge against similar backgrounds
            }
        }
    }

    @ViewBuilder private var surface: some View {
        if theme == .glass {
            if #available(macOS 26, *) {
                // A dark tint keeps white text readable over bright windows.
                Color.clear.glassEffect(.regular.tint(.black.opacity(0.35)), in: shape)
            } else {
                shape.fill(.ultraThinMaterial) // closest look on older macOS
            }
        } else {
            shape.fill(theme.fill)
        }
    }
}

/// One row of swatches.
struct ThemePicker: View {
    let themes: ThemeStore
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Theme.allCases) { option in
                let selected = option == themes.current
                Button {
                    withAnimation(.smooth(duration: 0.3)) { themes.select(option) }
                } label: {
                    VStack(spacing: 5) {
                        Circle()
                            .fill(option.fill)
                            .overlay { Circle().fill(option.accent).frame(width: 7, height: 7) }
                            .overlay { Circle().strokeBorder(theme.ink.opacity(0.3), lineWidth: 1) }
                            .frame(width: 24, height: 24)
                            .padding(3)
                            .overlay { Circle().strokeBorder(theme.ink.opacity(selected ? 0.9 : 0), lineWidth: 1.5) }
                        Text(option.name)
                            .font(.system(size: 10, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.name) theme")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 8)
        .background(theme.ink.opacity(0.07), in: .rect(cornerRadius: 11, style: .continuous))
    }
}

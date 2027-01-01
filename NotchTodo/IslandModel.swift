import Observation
import SwiftUI

/// UI state for one island. `@Observable` re-renders views that read a changed property.
@Observable
final class IslandModel {
    /// The fixed transparent window the island animates inside.
    static let canvasSize = CGSize(width: 480, height: 560)
    static let expandedWidth: CGFloat = 400

    let store: TaskStore
    let loginItem: LoginItem
    let themes: ThemeStore
    var geometry: ScreenGeometry
    var isExpanded = false
    /// True while the text field owns the keyboard.
    var isTyping = false
    /// True when a full-screen app covers a display without a notch: the pill slides away.
    var isTucked = false
    var draft = ""
    /// Measured by the view, so the panel grows with the list.
    var contentHeight: CGFloat = 100

    /// Set by the controller.
    @ObservationIgnored var beginTyping: () -> Void = {}

    init(geometry: ScreenGeometry, store: TaskStore, loginItem: LoginItem, themes: ThemeStore) {
        self.geometry = geometry
        self.store = store
        self.loginItem = loginItem
        self.themes = themes
    }

    var headerHeight: CGFloat {
        geometry.hasNotch ? geometry.notchSize.height : (isExpanded ? 38 : geometry.notchSize.height)
    }

    var size: CGSize {
        if isExpanded {
            return CGSize(width: Self.expandedWidth, height: headerHeight + contentHeight)
        }
        return CGSize(width: geometry.hasNotch ? geometry.notchSize.width + 2 * 36 : 76,
                      height: geometry.notchSize.height)
    }

    /// Screen area that reacts to the pointer, in AppKit coordinates (y points up).
    /// It reaches past the top edge because the pointer can rest exactly on it.
    var hotArea: CGRect {
        let top = geometry.screenFrame.maxY
        let height = isTucked && !isExpanded ? 2 : geometry.topInset + size.height
        return CGRect(x: geometry.centerX - size.width / 2, y: top - height,
                      width: size.width, height: height + 2)
    }
}

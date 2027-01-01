import AppKit

extension NSScreen {
    /// Stable hardware ID, so we can recognise a display after the arrangement changes.
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }
}

/// Where the collapsed island sits on one display.
/// AppKit's y axis points UP, so the top of a screen is `frame.maxY`.
struct ScreenGeometry: Equatable {
    let screenFrame: CGRect
    let hasNotch: Bool
    /// The physical notch, or an empty-width stand-in on displays without one.
    let notchSize: CGSize
    let centerX: CGFloat
    /// Gap between the top of the screen and the island. Zero when merging with a notch.
    let topInset: CGFloat

    init(screen: NSScreen) {
        screenFrame = screen.frame
        // macOS reports the usable menu bar areas left and right of the notch.
        // Whatever lies between them is the notch itself.
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea,
           right.minX > left.maxX {
            hasNotch = true
            notchSize = CGSize(width: right.minX - left.maxX, height: screen.safeAreaInsets.top)
            centerX = (left.maxX + right.minX) / 2
            topInset = 0
        } else {
            hasNotch = false
            notchSize = CGSize(width: 0, height: 26)
            centerX = screen.frame.midX
            topInset = 4
        }
    }
}

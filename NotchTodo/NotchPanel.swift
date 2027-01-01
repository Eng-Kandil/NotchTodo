import AppKit

/// A borderless, transparent window that floats above the menu bar.
///
/// `.nonactivatingPanel` is the key decision: this window can receive keystrokes
/// while the app you were using stays the active app.
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        // Show on every Space and over full-screen apps, stay put in Mission Control,
        // and stay out of the Cmd+` window cycle.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // Clicks fall through until the pointer is over the black shape.
        ignoresMouseEvents = true
    }

    /// Off by default so hovering or ticking a task never steals your keystrokes.
    /// Only clicking the text field turns it on.
    var acceptsKeyboard = false
    var onEscape: () -> Void = {}

    override var canBecomeKey: Bool { acceptsKeyboard }
    override var canBecomeMain: Bool { false }

    func takeKeyboard() {
        acceptsKeyboard = true
        makeKey()
    }

    /// Hands the keyboard back to the active app. macOS does that when a key panel
    /// disappears, so we pass focus to a tiny invisible panel and remove it. That avoids
    /// hiding (and flickering) the island itself.
    func releaseKeyboard() {
        acceptsKeyboard = false
        guard isKeyWindow else { return }
        makeFirstResponder(nil)
        let decoy = NotchPanel(contentRect: NSRect(x: frame.midX, y: frame.maxY - 1, width: 1, height: 1))
        decoy.acceptsKeyboard = true
        decoy.makeKeyAndOrderFront(nil)
        decoy.acceptsKeyboard = false
        decoy.orderOut(nil)
    }

    override func sendEvent(_ event: NSEvent) {
        let composing = (firstResponder as? NSTextView)?.hasMarkedText() ?? false
        if event.type == .keyDown, event.keyCode == 53 /* Escape */, !composing {
            onEscape()
        } else {
            super.sendEvent(event)
        }
    }

    /// Cmd+C/V/X/A/Z normally come from the Edit menu. We have no menu bar, so map them here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        // Ask for the Cmd version of the key, so this also works on non-Latin layouts.
        let key = event.characters(byApplyingModifiers: .command)?.lowercased()
        let action: Selector? = switch (flags, key) {
        case (.command, "x"): #selector(NSText.cut(_:))
        case (.command, "c"): #selector(NSText.copy(_:))
        case (.command, "v"): #selector(NSText.paste(_:))
        case (.command, "a"): #selector(NSText.selectAll(_:))
        case (.command, "z"): Selector(("undo:"))
        case ([.command, .shift], "z"): Selector(("redo:"))
        default: nil
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        return super.performKeyEquivalent(with: event)
    }

    // AppKit normally pushes windows below the menu bar; we want to overlap it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

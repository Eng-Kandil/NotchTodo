import AppKit
import SwiftUI

/// Owns the window for one display and decides when it opens, closes and takes the keyboard.
final class IslandController {
    let panel: NotchPanel
    let model: IslandModel
    /// Replaceable so the self-test can fake the pointer.
    var pointer: () -> CGPoint = { NSEvent.mouseLocation }

    private var pending: Task<Void, Never>?
    private var pendingExpansion: Bool?
    private var pollTimer: Timer?

    init(geometry: ScreenGeometry, store: TaskStore, loginItem: LoginItem, themes: ThemeStore) {
        model = IslandModel(geometry: geometry, store: store, loginItem: loginItem, themes: themes)
        panel = NotchPanel(contentRect: Self.windowFrame(for: geometry))
        let host = FirstClickHostingView(rootView: IslandView(model: model))
        host.sizingOptions = []   // we size the window; SwiftUI must not
        host.safeAreaRegions = [] // ignore the notch inset, we draw right over it
        panel.contentView = host
        panel.onEscape = { [weak self] in self?.dismiss() }
        model.beginTyping = { [weak self] in self?.beginTyping() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(panelLostKeyboard),
            name: NSWindow.didResignKeyNotification, object: panel)
        update(geometry: geometry)
    }

    func update(geometry: ScreenGeometry) {
        model.geometry = geometry
        panel.setFrame(Self.windowFrame(for: geometry), display: true)
        panel.orderFrontRegardless() // show without activating the app
    }

    func close() {
        pending?.cancel()
        pollTimer?.invalidate()
        panel.releaseKeyboard()
        panel.close()
    }

    // MARK: Hover

    func pointerMoved() {
        // Ignore drags: don't open mid-drag, don't close while selecting text.
        guard NSEvent.pressedMouseButtons == 0 else { return }
        let inside = model.hotArea.contains(pointer())
        // Outside the black shape the transparent window lets clicks through.
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }

        if inside {
            // A short delay avoids opening when the pointer just passes by.
            schedule(expanded: true, after: model.isTucked ? 0.25 : 0.08)
        } else {
            schedule(expanded: model.isTyping, after: 0.3)
        }
    }

    private func schedule(expanded: Bool, after delay: Double) {
        if model.isExpanded == expanded {
            pending?.cancel()
            pendingExpansion = nil
            return
        }
        guard pendingExpansion != expanded else { return } // already on its way
        pending?.cancel()
        pendingExpansion = expanded
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.setExpanded(expanded)
        }
    }

    private func setExpanded(_ expanded: Bool) {
        pending?.cancel()
        pendingExpansion = nil
        guard model.isExpanded != expanded else { return }
        if expanded { model.loginItem.refresh() } // it may have changed in System Settings
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let animation: Animation = calm ? .easeOut(duration: 0.15)
            : expanded ? .spring(response: 0.38, dampingFraction: 0.78)
            : .spring(response: 0.32, dampingFraction: 0.95)
        withAnimation(animation) { model.isExpanded = expanded }

        // While open, also poll the pointer: move events aren't reliably delivered
        // to a window whose app isn't active.
        pollTimer?.invalidate()
        pollTimer = nil
        if expanded {
            let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.pointerMoved() }
            }
            RunLoop.main.add(timer, forMode: .common)
            pollTimer = timer
        } else {
            panel.ignoresMouseEvents = true
        }
    }

    // MARK: Keyboard

    private func beginTyping() {
        panel.takeKeyboard()
        model.isTyping = true
    }

    private func endTyping() {
        guard model.isTyping else { return }
        model.isTyping = false
        panel.releaseKeyboard()
    }

    @objc private func panelLostKeyboard() { endTyping() }

    /// Escape, or a click / app switch / Space switch elsewhere.
    func dismiss() {
        endTyping()
        setExpanded(false)
    }

    func clickedOutside() {
        if model.isExpanded, !model.hotArea.contains(pointer()) { dismiss() }
    }

    func setTucked(_ tucked: Bool) {
        guard model.isTucked != tucked else { return }
        withAnimation(.smooth(duration: 0.25)) { model.isTucked = tucked }
    }

    private static func windowFrame(for g: ScreenGeometry) -> CGRect {
        let size = IslandModel.canvasSize
        return CGRect(x: g.centerX - size.width / 2, y: g.screenFrame.maxY - size.height,
                      width: size.width, height: size.height)
    }
}

/// Makes the first click count even though our app is never active.
private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

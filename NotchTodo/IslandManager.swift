import AppKit

/// Keeps exactly one island per display and feeds them system-wide events.
final class IslandManager {
    private var islands: [CGDirectDisplayID: IslandController] = [:]
    private var monitors: [Any?] = []
    private var fullScreenTimer: Timer?
    var all: [IslandController] { Array(islands.values) }

    private let store: TaskStore
    private let loginItem = LoginItem()
    private let themes: ThemeStore

    init(store: TaskStore, themes: ThemeStore) {
        self.store = store
        self.themes = themes
        syncScreens()
        observeSystem()
        watchPointer()
    }

    // MARK: Displays

    private func syncScreens() {
        let screens = NSScreen.screens
        let ids = Set(screens.map(\.displayID))
        for (id, island) in islands where !ids.contains(id) {
            island.close()
            islands[id] = nil
        }
        for screen in screens {
            let geometry = ScreenGeometry(screen: screen)
            if let island = islands[screen.displayID] {
                island.update(geometry: geometry)
            } else {
                islands[screen.displayID] = IslandController(geometry: geometry, store: store,
                                                                loginItem: loginItem, themes: themes)
            }
        }
        updateFullScreen()
    }

    private func observeSystem() {
        // Plug/unplug, resolution changes and display rearrangement.
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(contextChanged),
                              name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(contextChanged),
                              name: NSWorkspace.didActivateApplicationNotification, object: nil)
        // macOS has no "entered full screen" event for other apps, so check now and then.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateFullScreen() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        fullScreenTimer = timer
    }

    @objc private func screensChanged() { syncScreens() }

    @objc private func contextChanged() {
        all.forEach { $0.dismiss() }
        updateFullScreen()
    }

    // MARK: Pointer

    private func watchPointer() {
        // Global monitors see events headed for other apps, local ones see our own.
        // Mouse events need no special permission (keyboard events would).
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseUp, .rightMouseUp]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: moves) { [weak self] _ in
                self?.all.forEach { $0.pointerMoved() }
            },
            NSEvent.addLocalMonitorForEvents(matching: moves) { [weak self] event in
                self?.all.forEach { $0.pointerMoved() }
                return event
            },
            NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
                self?.all.forEach { $0.clickedOutside() }
            },
        ]
    }

    // MARK: Full screen

    /// On a notched display the island sits in the black strip beside the camera, so it can
    /// stay. A floating pill would cover content, so it tucks away until the pointer
    /// touches the top edge.
    private func updateFullScreen() {
        let pills = islands.filter { !$0.value.model.geometry.hasNotch }
        for island in all where island.model.geometry.hasNotch { island.setTucked(false) }
        guard !pills.isEmpty else { return }
        let covered = Self.windowFramesOfOtherApps()
        for (id, island) in pills {
            let display = CGDisplayBounds(id)
            island.setTucked(covered.contains { $0.contains(display) })
        }
    }

    /// Only reads window positions, which needs no screen recording permission.
    private static func windowFramesOfOtherApps() -> [CGRect] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.compactMap { window in
            guard window[kCGWindowLayer as String] as? Int == 0,
                  (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
    }
}

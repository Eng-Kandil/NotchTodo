#if DEBUG
import AppKit

/// Debug-only: `NotchTodo --selftest` drives the real windows and writes PNGs to the app's temp folder.
final class SelfTest {
    private let islands: IslandManager
    private let folder = FileManager.default.temporaryDirectory

    static var isRequested: Bool { CommandLine.arguments.contains("--selftest") }

    static let storeURL = FileManager.default.temporaryDirectory.appending(path: "selftest-\(getpid())/tasks.json")
    private let store: TaskStore
    private let themes: ThemeStore
    /// Separate settings, so tests never change your chosen theme.
    static let defaults = UserDefaults(suiteName: "selftest")!
    private var appSwitches = 0

    init(islands: IslandManager, store: TaskStore, themes: ThemeStore) {
        self.themes = themes
        self.islands = islands
        self.store = store
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
            center.addObserver(self, selector: #selector(appSwitched), name: name, object: nil)
        }
    }

    @objc private func appSwitched() { appSwitches += 1 }

    func run() async {
        await pause(0.8)
        for island in islands.all { await exercise(island) }
        await exerciseSystemEvents()
        await exerciseThemes()

        // Long list: must scroll inside the window, not outgrow it.
        for n in 1...20 { store.add("Task \(n) " + (n == 20 ? "with a title long enough that it has to wrap onto a second line" : "")) }
        for island in islands.all {
            let g = island.model.geometry
            island.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY) }
            island.pointerMoved()
        }
        await pause(0.9)
        for island in islands.all {
            print(island.model.size.height < 530 ? "PASS" : "FAIL", "long list fits:", island.model.size)
            snapshot(island, "long")
        }
        // The real "Open at login" switch, on and off again. Skipped if you turned it on.
        let login = LoginItem()
        if !login.isOn {
            login.set(true)
            let worked = login.isOn && login.errorMessage == nil
            login.set(false)
            print(worked && !login.isOn ? "PASS" : "FAIL", "open at login switches on and off", login.errorMessage ?? "")
        }
        // A damaged file must be kept, not overwritten.
        let bad = folder.appending(path: "selftest-\(getpid())/bad/tasks.json")
        try? FileManager.default.createDirectory(at: bad.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("oops".utf8).write(to: bad)
        let recovered = TaskStore(fileURL: bad)
        recovered.add("new")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: bad.deletingLastPathComponent().path)) ?? []
        print(files.count == 2 && recovered.items.count == 1 ? "PASS" : "FAIL", "damaged file is backed up")
        try? FileManager.default.removeItem(at: Self.storeURL.deletingLastPathComponent())
        print("DONE \(folder.path)")
        exit(0)
    }

    private func exercise(_ island: IslandController) async {
        let model = island.model, panel = island.panel
        appSwitches = 0
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let top = CGPoint(x: model.geometry.centerX, y: model.geometry.screenFrame.maxY)
        func check(_ name: String, _ ok: Bool) {
            print(ok ? "PASS" : "FAIL", model.geometry.hasNotch ? "notch" : "pill ", name)
        }

        snapshot(island, "collapsed")
        check("collapsed window lets clicks through", panel.ignoresMouseEvents)

        island.pointer = { top }
        island.pointerMoved()
        await pause(0.9)
        check("hover expands", model.isExpanded && !panel.ignoresMouseEvents)
        check("hover does not take the keyboard", !panel.isKeyWindow)

        // Click the text field, then type.
        click(panel, x: 200, yFromTop: model.geometry.topInset + model.headerHeight + 26)
        await pause(0.3)
        check("clicking the field takes the keyboard", panel.isKeyWindow && model.isTyping)
        type("Buy milk", into: panel)
        await pause(0.3)
        check("typing reaches the field", model.draft == "Buy milk")
        // NSApp.isActive is true here, but only inside our process. What counts is what
        // macOS did to the other app: no switch, and it keeps the menu bar.
        check("other app was never deactivated", appSwitches == 0
              && NSWorkspace.shared.frontmostApplication?.processIdentifier == front
              && NSWorkspace.shared.menuBarOwningApplication?.processIdentifier == front)
        key(panel, "\r", code: 36)
        await pause(0.4)
        check("Return adds the task", store.sorted.first?.title == "Buy milk" && model.draft.isEmpty)
        type("Call Sam", into: panel)
        key(panel, "\r", code: 36)
        await pause(0.4)
        check("focus stays for the next task", store.sorted.first?.title == "Call Sam")
        snapshot(island, "typing")

        island.pointer = { CGPoint(x: top.x, y: top.y - 700) }
        await pause(0.8)
        check("stays open while typing", model.isExpanded)
        key(panel, "\u{1b}", code: 53)
        await pause(0.8)
        check("Escape closes and releases the keyboard",
              !model.isExpanded && !panel.isKeyWindow && NSApp.keyWindow == nil)

        island.pointer = { top }
        island.pointerMoved()
        await pause(0.8)
        // Row 1 sits under the header and the field.
        let rowY = model.geometry.topInset + model.headerHeight + 8 + 36 + 8 + 17
        let open = store.remaining
        click(panel, x: 40 + 14 + 14, yFromTop: rowY)
        await pause(0.5)
        check("clicking the circle completes a task", store.remaining == open - 1)
        check("completing does not take the keyboard", !panel.isKeyWindow)
        snapshot(island, "checked")
        let total = store.items.count
        click(panel, x: 480 - 40 - 14 - 14, yFromTop: rowY)
        await pause(0.5)
        check("clicking x deletes a task", store.items.count == total - 1)
        check("saved file matches", TaskStore(fileURL: Self.storeURL).items == store.items)
        island.pointer = { CGPoint(x: top.x, y: top.y - 700) }
        await pause(1)
        check("leaving collapses", !model.isExpanded && panel.ignoresMouseEvents)
        island.pointer = { NSEvent.mouseLocation }
    }

    private func exerciseSystemEvents() async {
        func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", "system", name) }
        for island in islands.all {
            let behavior = island.panel.collectionBehavior
            check("joins all Spaces and full screen",
                  behavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary]) && island.panel.isOnActiveSpace)
        }

        // Re-announce displays: islands must be reused, one per display.
        let before = Set(islands.all.map { ObjectIdentifier($0) })
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        check("display change keeps one island per display",
              Set(islands.all.map { ObjectIdentifier($0) }) == before && before.count == NSScreen.screens.count)

        // Changing Space while typing must close the panel and give the keyboard back.
        if let island = islands.all.first {
            let g = island.model.geometry
            island.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY) }
            island.pointerMoved()
            await pause(0.6)
            island.model.beginTyping()
            await pause(0.2)
            let wasKey = island.panel.isKeyWindow
            island.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY - 700) }
            NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
            await pause(0.3)
            check("Space change closes and frees the keyboard",
                  wasKey && !island.model.isExpanded && !island.panel.isKeyWindow)
        }

        // A nearly invisible, click-through window stands in for a full-screen app.
        guard let pill = islands.all.first(where: { !$0.model.geometry.hasNotch }) else { return }
        let g = pill.model.geometry
        pill.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY - 700) }
        let cover = NSPanel(contentRect: g.screenFrame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        cover.level = .normal
        cover.hidesOnDeactivate = false
        cover.alphaValue = 0.02
        cover.ignoresMouseEvents = true
        cover.setFrame(g.screenFrame, display: true)
        cover.orderFrontRegardless()
        await pause(3.5)
        check("pill tucks away in full screen", pill.model.isTucked)
        snapshot(pill, "tucked")
        pill.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY) }
        pill.pointerMoved()
        await pause(0.9)
        check("top edge reveals it", pill.model.isExpanded)
        pill.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY - 700) }
        cover.orderOut(nil)
        await pause(3.5)
        check("pill returns afterwards", !pill.model.isTucked && !pill.model.isExpanded)
    }

    /// Brightness of the collapsed island just inside its left edge, clear of the icon.
    private func edgeBrightness(_ island: IslandController) -> CGFloat {
        guard let view = island.panel.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return -1 }
        view.cacheDisplay(in: view.bounds, to: rep)
        let scale = CGFloat(rep.pixelsWide) / view.bounds.width
        let x = (view.bounds.width - island.model.size.width) / 2 + 5
        let y = island.model.geometry.topInset + island.model.size.height / 2
        return rep.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.deviceRGB)?.brightnessComponent ?? -1
    }

    /// Darkest pixel where the collapsed list icon is drawn.
    private func darkestIconPixel(_ island: IslandController) -> CGFloat {
        guard let view = island.panel.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return -1 }
        view.cacheDisplay(in: view.bounds, to: rep)
        let scale = CGFloat(rep.pixelsWide) / view.bounds.width
        let left = (view.bounds.width - island.model.size.width) / 2
        let top = island.model.geometry.topInset
        var darkest: CGFloat = 1
        for x in stride(from: left + 12, to: left + 27, by: 0.5) {
            for y in stride(from: top + 7, to: top + island.model.size.height - 7, by: 0.5) {
                let color = rep.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.deviceRGB)
                darkest = min(darkest, color?.brightnessComponent ?? 1)
            }
        }
        return darkest
    }

    private func exerciseThemes() async {
        func check(_ name: String, _ ok: Bool) { print(ok ? "PASS" : "FAIL", "themes", name) }
        check("Classic is the default", themes.current == .classic)
        for island in islands.all {
            let g = island.model.geometry
            island.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY) }
            island.pointerMoved()
        }
        await pause(0.9)
        guard let island = islands.all.first else { return }
        let before = island.model.size.height
        // Palette button: left of Quit in the bottom row.
        click(island.panel, x: 480 - 40 - 72, yFromTop: island.model.geometry.topInset + before - 27)
        await pause(0.6)
        check("palette button opens the picker", island.model.size.height > before + 40)
        // Second of five equal swatches, just above the settings row.
        click(island.panel, x: 40 + 14 + 372 * 0.3, yFromTop: island.model.geometry.topInset + island.model.size.height - 75)
        await pause(0.5)
        check("clicking a swatch selects it", themes.current == .glass)
        check("choosing a theme does not take the keyboard", !island.panel.isKeyWindow)
        for theme in Theme.allCases {
            themes.select(theme)
            await pause(0.5)
            for island in islands.all { snapshot(island, "theme-\(theme.rawValue)") }
        }
        check("choice survives a relaunch", ThemeStore(defaults: Self.defaults).current == .terminal)
        for island in islands.all {
            let g = island.model.geometry
            island.pointer = { CGPoint(x: g.centerX, y: g.screenFrame.maxY - 700) }
        }
        await pause(1)
        for theme in Theme.allCases {
            themes.select(theme)
            await pause(0.5)
            for island in islands.all {
                snapshot(island, "collapsed-\(theme.rawValue)")
                guard theme == .paper || theme == .classic else { continue }
                let bright = edgeBrightness(island)
                if theme == .paper {
                    check("icon is dark on Paper", darkestIconPixel(island) < 0.5)
                }
                check("collapsed \(island.model.geometry.hasNotch ? "notch" : "pill") follows \(theme.name)",
                      theme == .paper ? bright > 0.8 : bright < 0.1)
            }
        }
        themes.select(.classic)
        Self.defaults.removePersistentDomain(forName: "selftest")
    }

    private func click(_ panel: NSPanel, x: CGFloat, yFromTop: CGFloat) {
        let point = CGPoint(x: x, y: panel.frame.height - yFromTop)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            else { continue }
            NSApp.sendEvent(event)
        }
    }

    private func type(_ text: String, into panel: NSPanel) {
        for character in text { key(panel, String(character), code: 0) }
    }

    private func key(_ panel: NSPanel, _ characters: String, code: UInt16, flags: NSEvent.ModifierFlags = []) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code) else { return }
        NSApp.sendEvent(event)
    }

    private func pause(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }

    private func snapshot(_ island: IslandController, _ name: String) {
        guard let view = island.panel.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.lockFocus()
        NSColor.systemTeal.setFill()
        view.bounds.fill()
        rep.draw(in: view.bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        let kind = island.model.geometry.hasNotch ? "notch" : "pill"
        try? png.write(to: folder.appending(path: "\(kind)-\(name).png"))
    }
}
#endif

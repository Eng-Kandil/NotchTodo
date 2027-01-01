import AppKit

/// Entry point. `LSUIElement` (a build setting) plus `.accessory` keep us out of the Dock.
@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var islands: IslandManager?
    private let singleCopy = SingleCopy()

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if SelfTest.isRequested { return startSelfTest() }
        #endif
        Task {
            guard await singleCopy.takeOver() else { return NSApp.terminate(nil) }
            islands = IslandManager(store: TaskStore(), themes: ThemeStore())
        }
    }

    #if DEBUG
    /// Uses its own files, so it can run beside the real app.
    private func startSelfTest() {
        let store = TaskStore(fileURL: SelfTest.storeURL)
        let themes = ThemeStore(defaults: SelfTest.defaults)
        let islands = IslandManager(store: store, themes: themes)
        self.islands = islands
        Task { await SelfTest(islands: islands, store: store, themes: themes).run() }
    }
    #endif
}

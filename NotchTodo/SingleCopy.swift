import AppKit

/// Makes sure only one copy of the app runs. Two copies would each keep their own list
/// and overwrite each other's saved tasks.
///
/// Debug builds are a separate app, "NotchTodo Dev", with its own tasks. They still take
/// turns with the installed app, because both draw in the same place.
///
/// The newest copy wins: it announces itself, and older ones quit. A sandboxed app isn't
/// allowed to close other apps, but it can broadcast a message that they act on.
final class SingleCopy {
    private static let installedID = "local.notchtodo.app"
    private let bundleIDs = [installedID, "\(installedID).dev"]
    private let startedAt = Date.now.timeIntervalSince1970
    private var messageName: Notification.Name { .init("\(Self.installedID).newCopyStarted") }
    private var center: DistributedNotificationCenter { .default() }

    /// Returns true once this is the only copy, so it is safe to load the tasks.
    /// Returns false if an older copy doesn't quit; then this one should.
    func takeOver() async -> Bool {
        // `.deliverImmediately`: messages are otherwise held back while an app is inactive,
        // and ours always is.
        center.addObserver(self, selector: #selector(newCopyStarted), name: messageName,
                           object: nil, suspensionBehavior: .deliverImmediately)
        center.postNotificationName(messageName, object: "\(startedAt) \(getpid())",
                                    userInfo: nil, options: .deliverImmediately)
        for _ in 0..<30 { // up to 3 seconds
            if others.isEmpty { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return others.isEmpty
    }

    private var others: [NSRunningApplication] {
        bundleIDs.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }
            .filter { $0.processIdentifier != getpid() && !$0.isTerminated }
    }

    @objc private func newCopyStarted(_ message: Notification) {
        let parts = (message.object as? String ?? "").split(separator: " ")
        guard parts.count == 2, let time = Double(parts[0]), let pid = Int32(parts[1]) else { return }
        // Only give way to a newer copy, so two started together can't both quit.
        if (time, pid) > (startedAt, getpid()) { NSApp.terminate(nil) }
    }
}

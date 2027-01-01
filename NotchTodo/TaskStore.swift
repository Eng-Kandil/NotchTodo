import Foundation
import Observation

nonisolated struct TodoItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var isDone = false
}

/// The single source of truth, shared by every display. Saves to a small JSON file on each change.
@Observable
final class TaskStore {
    private(set) var items: [TodoItem] = []
    private(set) var errorMessage: String?
    @ObservationIgnored private let fileURL: URL

    /// Inside the sandbox this is ~/Library/Containers/local.notchtodo.app/Data/Library/Application Support/
    static var defaultURL: URL { .applicationSupportDirectory.appending(path: "NotchTodo/tasks.json") }

    init(fileURL: URL = TaskStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    var remaining: Int { items.count { !$0.isDone } }
    /// Open tasks first, finished ones below.
    var sorted: [TodoItem] { items.filter { !$0.isDone } + items.filter(\.isDone) }

    @discardableResult
    func add(_ title: String) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return false }
        items.insert(TodoItem(title: title), at: 0)
        save()
        return true
    }

    func toggle(_ id: TodoItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDone.toggle()
        save()
    }

    func delete(_ id: TodoItem.ID) {
        items.removeAll { $0.id == id }
        save()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return } // first launch
        do {
            items = try JSONDecoder().decode([TodoItem].self, from: Data(contentsOf: fileURL))
        } catch {
            // Keep the unreadable file so the next save can't overwrite it.
            let backup = fileURL.deletingLastPathComponent()
                .appending(path: "tasks-unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            errorMessage = "Your saved tasks couldn't be read. A copy was kept."
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            // `.atomic` writes a temp file and swaps it in, so a crash can't leave half a file.
            try JSONEncoder().encode(items).write(to: fileURL, options: .atomic)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't save your tasks: \(error.localizedDescription)"
        }
    }
}

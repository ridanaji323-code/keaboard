import UIKit

final class ClipboardStore {
    static let shared = ClipboardStore()
    private let key = "clipHistory"
    private var lastChange = -1
    private(set) var items: [String]

    private init() {
        items = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    /// Reads the system pasteboard (needs Full Access) and stores new content.
    func capture() {
        let pb = UIPasteboard.general
        guard pb.changeCount != lastChange else { return }
        lastChange = pb.changeCount
        if let s = pb.string, !s.isEmpty { add(s) }
    }

    func add(_ s: String) {
        items.removeAll { $0 == s }
        items.insert(s, at: 0)
        if items.count > 300 { items.removeLast(items.count - 300) }
        save()
    }

    func remove(at index: Int) {
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func save() {
        UserDefaults.standard.set(items, forKey: key)
    }
}

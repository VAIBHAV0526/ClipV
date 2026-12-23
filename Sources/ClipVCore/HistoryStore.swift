import Foundation

public enum HistoryTab: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case pinned = "Pinned"

    public var id: String { rawValue }
}

public final class HistoryStore {
    public private(set) var items: [ClipboardItem] = []
    public let storageDirectory: URL
    public let imagesDirectory: URL
    public let historyFileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(storageDirectory: URL) {
        self.storageDirectory = storageDirectory
        self.imagesDirectory = storageDirectory.appendingPathComponent("images", isDirectory: true)
        self.historyFileURL = storageDirectory.appendingPathComponent("history.json")

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public static var defaultStorageDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("ClipV", isDirectory: true)
    }

    public func ensureDirectories() throws {
        try FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
    }

    public func load() {
        guard FileManager.default.fileExists(atPath: historyFileURL.path) else {
            items = []
            return
        }
        do {
            let data = try Data(contentsOf: historyFileURL)
            let loaded = try decoder.decode([ClipboardItem].self, from: data)
            items = sortItems(loaded)
        } catch {
            items = []
        }
    }

    public func save(persistToDisk: Bool = true) {
        guard persistToDisk else { return }
        do {
            try ensureDirectories()
            let data = try encoder.encode(items)
            try data.write(to: historyFileURL, options: .atomic)
        } catch {
            // Silently ignore transient write errors to keep UI responsive.
        }
    }

    @discardableResult
    public func add(_ item: ClipboardItem, maxItems: Int, persistToDisk: Bool = true) -> ClipboardItem {
        let now = item.lastCopiedAt

        if let existingIndex = items.firstIndex(where: { $0.contentHash == item.contentHash }) {
            var existing = items.remove(at: existingIndex)
            existing.lastCopiedAt = now
            if let source = item.sourceAppName, !source.isEmpty {
                existing.sourceAppName = source
                existing.sourceAppBundleID = item.sourceAppBundleID
            }
            if existing.rtfDataBase64 == nil {
                existing.rtfDataBase64 = item.rtfDataBase64
            }
            if let newImageFile = item.imageFileName, newImageFile != existing.imageFileName {
                removeImageFile(named: newImageFile)
            }
            items.insert(existing, at: 0)
            items = sortItems(items)
            prune(maxItems: maxItems)
            save(persistToDisk: persistToDisk)
            return existing
        }

        items.insert(item, at: 0)
        items = sortItems(items)
        prune(maxItems: maxItems)
        save(persistToDisk: persistToDisk)
        return item
    }

    public func togglePin(id: UUID, persistToDisk: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        if items[index].isPinned {
            // Place newly pinned item at the top of pinned order
            let currentMin = items.compactMap { $0.isPinned && $0.id != id ? $0.pinOrder : nil }.min() ?? 0
            items[index].pinOrder = currentMin - 1
        } else {
            items[index].pinOrder = nil
        }
        normalizePinOrder()
        items = sortItems(items)
        save(persistToDisk: persistToDisk)
    }

    /// Reorders a pinned item to `targetIndex` within the pinned items list (0-based).
    public func reorderPin(id: UUID, toIndex targetIndex: Int, persistToDisk: Bool = true) {
        var pinned = items.filter(\.isPinned)
        guard let fromIndex = pinned.firstIndex(where: { $0.id == id }) else { return }
        let clampedTarget = min(max(targetIndex, 0), max(pinned.count - 1, 0))
        guard fromIndex != clampedTarget else { return }

        let moved = pinned.remove(at: fromIndex)
        pinned.insert(moved, at: clampedTarget)

        let orderMap = Dictionary(uniqueKeysWithValues: pinned.enumerated().map { ($1.id, $0) })
        for i in items.indices {
            if let newOrder = orderMap[items[i].id] {
                items[i].pinOrder = newOrder
            }
        }
        items = sortItems(items)
        save(persistToDisk: persistToDisk)
    }

    /// Moves a pinned item relative to its current position (e.g., -1 for up, +1 for down).
    public func movePin(id: UUID, by delta: Int, persistToDisk: Bool = true) {
        let pinned = items.filter(\.isPinned)
        guard let fromIndex = pinned.firstIndex(where: { $0.id == id }) else { return }
        reorderPin(id: id, toIndex: fromIndex + delta, persistToDisk: persistToDisk)
    }

    /// Moves a pinned item to the position currently occupied by another pinned item.
    public func movePin(id: UUID, toPositionOf targetID: UUID, persistToDisk: Bool = true) {
        guard id != targetID else { return }
        let pinned = items.filter(\.isPinned)
        guard let targetIndex = pinned.firstIndex(where: { $0.id == targetID }) else { return }
        reorderPin(id: id, toIndex: targetIndex, persistToDisk: persistToDisk)
    }

    public func markCopied(id: UUID, at date: Date = Date(), persistToDisk: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].lastCopiedAt = date
        items = sortItems(items)
        save(persistToDisk: persistToDisk)
    }

    public func delete(id: UUID, persistToDisk: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let removed = items.remove(at: index)
        if let imageFile = removed.imageFileName {
            removeImageFile(named: imageFile)
        }
        save(persistToDisk: persistToDisk)
    }

    public func clearUnpinned(persistToDisk: Bool = true) {
        let toRemove = items.filter { !$0.isPinned }
        for item in toRemove {
            if let imageFile = item.imageFileName {
                removeImageFile(named: imageFile)
            }
        }
        items.removeAll { !$0.isPinned }
        save(persistToDisk: persistToDisk)
    }

    public func clearAll(persistToDisk: Bool = true) {
        for item in items {
            if let imageFile = item.imageFileName {
                removeImageFile(named: imageFile)
            }
        }
        items.removeAll()
        save(persistToDisk: persistToDisk)
    }

    public func prune(maxItems: Int) {
        let limit = max(1, maxItems)
        var unpinnedCount = 0
        var kept: [ClipboardItem] = []

        for item in items {
            if item.isPinned {
                kept.append(item)
            } else if unpinnedCount < limit {
                unpinnedCount += 1
                kept.append(item)
            } else {
                if let imageFile = item.imageFileName {
                    removeImageFile(named: imageFile)
                }
            }
        }
        items = kept
    }

    public func filtered(tab: HistoryTab, query: String) -> [ClipboardItem] {
        let base: [ClipboardItem]
        switch tab {
        case .all:
            base = items
        case .pinned:
            base = items.filter(\.isPinned)
        }

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return base }

        let lowered = trimmedQuery.lowercased()
        return base.filter { item in
            if let text = item.text, text.lowercased().contains(lowered) {
                return true
            }
            if let app = item.sourceAppName, app.lowercased().contains(lowered) {
                return true
            }
            if let paths = item.filePaths, paths.contains(where: { $0.lowercased().contains(lowered) }) {
                return true
            }
            if item.kind.rawValue.lowercased().contains(lowered) {
                return true
            }
            return false
        }
    }

    public func saveImageData(_ pngData: Data) throws -> String {
        try ensureDirectories()
        let fileName = "\(UUID().uuidString).png"
        let url = imagesDirectory.appendingPathComponent(fileName)
        try pngData.write(to: url, options: .atomic)
        return fileName
    }

    public func imageURL(for fileName: String) -> URL {
        imagesDirectory.appendingPathComponent(fileName)
    }

    public var pinnedCount: Int {
        items.reduce(0) { $0 + ($1.isPinned ? 1 : 0) }
    }

    private func normalizePinOrder() {
        let pinnedSorted = items.filter(\.isPinned).sorted { lhs, rhs in
            let lo = lhs.pinOrder ?? Int.max
            let ro = rhs.pinOrder ?? Int.max
            if lo != ro { return lo < ro }
            return lhs.lastCopiedAt > rhs.lastCopiedAt
        }
        let orderMap = Dictionary(uniqueKeysWithValues: pinnedSorted.enumerated().map { ($1.id, $0) })
        for i in items.indices where items[i].isPinned {
            items[i].pinOrder = orderMap[items[i].id]
        }
    }

    private func sortItems(_ list: [ClipboardItem]) -> [ClipboardItem] {
        list.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            if lhs.isPinned && rhs.isPinned {
                let lo = lhs.pinOrder ?? Int.max
                let ro = rhs.pinOrder ?? Int.max
                if lo != ro { return lo < ro }
            }
            return lhs.lastCopiedAt > rhs.lastCopiedAt
        }
    }

    private func removeImageFile(named fileName: String) {
        let url = imagesDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: url)
    }
}

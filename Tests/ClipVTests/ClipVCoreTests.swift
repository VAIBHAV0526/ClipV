import Foundation
import Testing
@testable import ClipVCore

struct ClipVCoreTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipVTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func colorDetection() {
        let hex6 = ContentDetector.classifyText("#3B82F6")
        #expect(hex6.0 == .color)
        #expect(hex6.1 != nil)
        #expect(abs((hex6.1?.red ?? 0) - (0x3B / 255.0)) < 0.001)
        #expect(abs((hex6.1?.green ?? 0) - (0x82 / 255.0)) < 0.001)
        #expect(abs((hex6.1?.blue ?? 0) - (0xF6 / 255.0)) < 0.001)

        let hex3 = ContentDetector.classifyText("#f0a")
        #expect(hex3.0 == .color)
        #expect(abs((hex3.1?.red ?? 0) - 1.0) < 0.001)
        #expect(abs((hex3.1?.green ?? 0) - 0.0) < 0.001)

        let rgba = ContentDetector.classifyText("rgba(10, 20, 30, 0.5)")
        #expect(rgba.0 == .color)
        #expect(abs((rgba.1?.alpha ?? 0) - 0.5) < 0.001)

        let invalid = ContentDetector.classifyText("#ZZZZZZ")
        #expect(invalid.0 == .text)
    }

    @Test func urlAndCodeDetection() {
        #expect(ContentDetector.classifyText("https://github.com/VAIBHAV0526/ClipV").0 == .url)
        #expect(ContentDetector.classifyText("mailto:hello@example.com").0 == .url)
        #expect(ContentDetector.classifyText("not a url at all").0 == .text)

        let swiftSnippet = """
        func greet(name: String) -> String {
            return "Hello, \\(name)!"
        }
        """
        #expect(ContentDetector.classifyText(swiftSnippet).0 == .code)
    }

    @Test func deduplicationPreservesPinnedState() throws {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = HistoryStore(storageDirectory: tempDir)
        let hash = ClipboardItem.sha256Hex(of: "text:Hello")

        let first = ClipboardItem(
            kind: .text,
            text: "Hello",
            sourceAppName: "Notes",
            lastCopiedAt: Date(timeIntervalSince1970: 100),
            contentHash: hash
        )
        let added = store.add(first, maxItems: 10, persistToDisk: false)
        store.togglePin(id: added.id, persistToDisk: false)

        let second = ClipboardItem(
            kind: .text,
            text: "Other",
            lastCopiedAt: Date(timeIntervalSince1970: 200),
            contentHash: ClipboardItem.sha256Hex(of: "text:Other")
        )
        store.add(second, maxItems: 10, persistToDisk: false)

        let duplicate = ClipboardItem(
            kind: .text,
            text: "Hello",
            sourceAppName: "Safari",
            lastCopiedAt: Date(timeIntervalSince1970: 300),
            contentHash: hash
        )
        store.add(duplicate, maxItems: 10, persistToDisk: false)

        #expect(store.items.count == 2)
        #expect(store.items[0].isPinned == true)
        #expect(store.items[0].text == "Hello")
        #expect(store.items[0].sourceAppName == "Safari")
        #expect(store.items[0].lastCopiedAt == Date(timeIntervalSince1970: 300))
    }

    @Test func pinnedSurvivesClearUnpinnedAndPruning() throws {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = HistoryStore(storageDirectory: tempDir)

        let pinned = ClipboardItem(
            kind: .text,
            text: "Keep me",
            lastCopiedAt: Date(timeIntervalSince1970: 10),
            isPinned: true,
            contentHash: ClipboardItem.sha256Hex(of: "text:Keep me")
        )
        store.add(pinned, maxItems: 2, persistToDisk: false)

        for i in 1...5 {
            store.add(
                ClipboardItem(
                    kind: .text,
                    text: "Temp \(i)",
                    lastCopiedAt: Date(timeIntervalSince1970: Double(100 + i)),
                    contentHash: ClipboardItem.sha256Hex(of: "text:Temp \(i)")
                ),
                maxItems: 2,
                persistToDisk: false
            )
        }

        #expect(store.items.count == 3) // 1 pinned + 2 unpinned
        #expect(store.items.contains { $0.text == "Keep me" && $0.isPinned })

        store.clearUnpinned(persistToDisk: false)
        #expect(store.items.count == 1)
        #expect(store.items.first?.text == "Keep me")
    }

    @Test func searchAndTabFiltering() throws {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = HistoryStore(storageDirectory: tempDir)
        store.add(
            ClipboardItem(kind: .url, text: "https://developer.apple.com", sourceAppName: "Safari", isPinned: true, contentHash: "1"),
            maxItems: 10,
            persistToDisk: false
        )
        store.add(
            ClipboardItem(kind: .text, text: "Meeting notes for Monday", sourceAppName: "Notes", contentHash: "2"),
            maxItems: 10,
            persistToDisk: false
        )

        #expect(store.filtered(tab: .all, query: "").count == 2)
        #expect(store.filtered(tab: .pinned, query: "").count == 1)
        #expect(store.filtered(tab: .all, query: "safari").count == 1)
        #expect(store.filtered(tab: .all, query: "monday").count == 1)
        #expect(store.filtered(tab: .pinned, query: "monday").count == 0)
    }

    @Test func persistenceRoundTrip() throws {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store1 = HistoryStore(storageDirectory: tempDir)
        store1.add(
            ClipboardItem(kind: .color, text: "#10B981", isPinned: true, contentHash: "c1", detectedColor: ContentDetector.parseColor("#10B981")),
            maxItems: 10,
            persistToDisk: true
        )

        let store2 = HistoryStore(storageDirectory: tempDir)
        store2.load()
        #expect(store2.items.count == 1)
        #expect(store2.items[0].text == "#10B981")
        #expect(store2.items[0].isPinned == true)
        #expect(store2.items[0].detectedColor != nil)
    }

    @Test func privacyFilter() {
        #expect(PrivacyFilter.containsSensitiveType(["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        #expect(PrivacyFilter.containsSensitiveType(["org.nspasteboard.TransientType"]))
        #expect(!PrivacyFilter.containsSensitiveType(["public.utf8-plain-text", "public.rtf"]))

        #expect(PrivacyFilter.isIgnoredApp(bundleID: "com.1password.1password", ignoredList: PrivacyFilter.defaultIgnoredBundleIDs))
        #expect(!PrivacyFilter.isIgnoredApp(bundleID: "com.apple.Safari", ignoredList: PrivacyFilter.defaultIgnoredBundleIDs))
    }

    @Test func hotkeyDisplayString() {
        #expect(HotkeyConfig.defaultHotkey.displayString == "⇧⌘V")
        let optCmdV = HotkeyConfig(keyCode: 9, carbonModifiers: HotkeyConfig.optionMask | HotkeyConfig.cmdMask)
        #expect(optCmdV.displayString == "⌥⌘V")
        #expect(optCmdV.isValid)
        #expect(!HotkeyConfig(keyCode: 9, carbonModifiers: 0).isValid)
    }

    @Test func relativeTimeFormatter() {
        let now = Date(timeIntervalSince1970: 10000)
        #expect(RelativeTimeFormatter.string(from: now.addingTimeInterval(-3), relativeTo: now) == "now")
        #expect(RelativeTimeFormatter.string(from: now.addingTimeInterval(-42), relativeTo: now) == "42s")
        #expect(RelativeTimeFormatter.string(from: now.addingTimeInterval(-180), relativeTo: now) == "3m")
        #expect(RelativeTimeFormatter.string(from: now.addingTimeInterval(-7200), relativeTo: now) == "2h")
        #expect(RelativeTimeFormatter.string(from: now.addingTimeInterval(-172800), relativeTo: now) == "2d")
    }

    @Test func pinReorderingAndPersistence() throws {
        let tempDir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = HistoryStore(storageDirectory: tempDir)
        let a = store.add(
            ClipboardItem(kind: .text, text: "Alpha", lastCopiedAt: Date(timeIntervalSince1970: 100), contentHash: "a"),
            maxItems: 10,
            persistToDisk: false
        )
        let b = store.add(
            ClipboardItem(kind: .text, text: "Beta", lastCopiedAt: Date(timeIntervalSince1970: 200), contentHash: "b"),
            maxItems: 10,
            persistToDisk: false
        )
        let c = store.add(
            ClipboardItem(kind: .text, text: "Gamma", lastCopiedAt: Date(timeIntervalSince1970: 300), contentHash: "c"),
            maxItems: 10,
            persistToDisk: false
        )

        store.togglePin(id: a.id, persistToDisk: false)
        store.togglePin(id: b.id, persistToDisk: false)
        store.togglePin(id: c.id, persistToDisk: true)

        // Most recently pinned lands at index 0: [Gamma, Beta, Alpha]
        #expect(store.filtered(tab: .pinned, query: "").map(\.text) == ["Gamma", "Beta", "Alpha"])

        // Move Alpha to top
        store.movePin(id: a.id, toPositionOf: c.id, persistToDisk: true)
        #expect(store.filtered(tab: .pinned, query: "").map(\.text) == ["Alpha", "Gamma", "Beta"])

        // Move Gamma down by 1 -> [Alpha, Beta, Gamma]
        store.movePin(id: c.id, by: 1, persistToDisk: true)
        #expect(store.filtered(tab: .pinned, query: "").map(\.text) == ["Alpha", "Beta", "Gamma"])

        // Verify order survives reload from disk
        let reloaded = HistoryStore(storageDirectory: tempDir)
        reloaded.load()
        #expect(reloaded.filtered(tab: .pinned, query: "").map(\.text) == ["Alpha", "Beta", "Gamma"])
    }

    @Test func emojiCatalogSearchAndRecents() {
        let arrowMatches = EmojiCatalog.filtered(category: .all, query: "arrow", recentSymbols: [])
        #expect(arrowMatches.contains { $0.symbol == "→" })

        let rupeeMatches = EmojiCatalog.filtered(category: .all, query: "rupee", recentSymbols: [])
        #expect(rupeeMatches.contains { $0.symbol == "₹" })

        let cmdMatches = EmojiCatalog.filtered(category: .macKeys, query: "cmd", recentSymbols: [])
        #expect(cmdMatches.contains { $0.symbol == "⌘" })

        let withRecent = EmojiCatalog.filtered(category: .all, query: "", recentSymbols: ["🚀", "₹"])
        #expect(withRecent[0].symbol == "🚀")
        #expect(withRecent[1].symbol == "₹")

        let onlyRecent = EmojiCatalog.filtered(category: .recent, query: "", recentSymbols: ["🔥", "⌘"])
        #expect(onlyRecent.map(\.symbol) == ["🔥", "⌘"])
    }
}

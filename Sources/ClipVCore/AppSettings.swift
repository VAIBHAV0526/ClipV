import Combine
import Foundation

public final class AppSettings: ObservableObject {
    private enum Keys {
        static let maxHistoryItems = "clipv.maxHistoryItems"
        static let persistHistory = "clipv.persistHistory"
        static let pasteAsPlainTextByDefault = "clipv.pasteAsPlainTextByDefault"
        static let isPaused = "clipv.isPaused"
        static let autoPasteEnabled = "clipv.autoPasteEnabled"
        static let hotkey = "clipv.hotkey"
        static let ignoredBundleIDs = "clipv.ignoredBundleIDs"
        static let showCharacterCount = "clipv.showCharacterCount"
        static let recentEmojis = "clipv.recentEmojis"
    }

    private let defaults: UserDefaults

    @Published public var maxHistoryItems: Int {
        didSet { defaults.set(maxHistoryItems, forKey: Keys.maxHistoryItems) }
    }

    @Published public var persistHistory: Bool {
        didSet { defaults.set(persistHistory, forKey: Keys.persistHistory) }
    }

    @Published public var pasteAsPlainTextByDefault: Bool {
        didSet { defaults.set(pasteAsPlainTextByDefault, forKey: Keys.pasteAsPlainTextByDefault) }
    }

    @Published public var isPaused: Bool {
        didSet { defaults.set(isPaused, forKey: Keys.isPaused) }
    }

    @Published public var autoPasteEnabled: Bool {
        didSet { defaults.set(autoPasteEnabled, forKey: Keys.autoPasteEnabled) }
    }

    @Published public var hotkey: HotkeyConfig {
        didSet {
            if let data = try? JSONEncoder().encode(hotkey) {
                defaults.set(data, forKey: Keys.hotkey)
            }
        }
    }

    @Published public var ignoredBundleIDs: [String] {
        didSet { defaults.set(ignoredBundleIDs, forKey: Keys.ignoredBundleIDs) }
    }

    @Published public var showCharacterCount: Bool {
        didSet { defaults.set(showCharacterCount, forKey: Keys.showCharacterCount) }
    }

    @Published public var recentEmojis: [String] {
        didSet { defaults.set(recentEmojis, forKey: Keys.recentEmojis) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedMax = defaults.integer(forKey: Keys.maxHistoryItems)
        self.maxHistoryItems = storedMax > 0 ? storedMax : 100

        if defaults.object(forKey: Keys.persistHistory) != nil {
            self.persistHistory = defaults.bool(forKey: Keys.persistHistory)
        } else {
            self.persistHistory = true
        }

        self.pasteAsPlainTextByDefault = defaults.bool(forKey: Keys.pasteAsPlainTextByDefault)
        self.isPaused = defaults.bool(forKey: Keys.isPaused)

        if defaults.object(forKey: Keys.autoPasteEnabled) != nil {
            self.autoPasteEnabled = defaults.bool(forKey: Keys.autoPasteEnabled)
        } else {
            self.autoPasteEnabled = true
        }

        if let data = defaults.data(forKey: Keys.hotkey),
           let decoded = try? JSONDecoder().decode(HotkeyConfig.self, from: data),
           decoded.isValid {
            self.hotkey = decoded
        } else {
            self.hotkey = .defaultHotkey
        }

        if let list = defaults.stringArray(forKey: Keys.ignoredBundleIDs) {
            self.ignoredBundleIDs = list
        } else {
            self.ignoredBundleIDs = PrivacyFilter.defaultIgnoredBundleIDs
        }

        if defaults.object(forKey: Keys.showCharacterCount) != nil {
            self.showCharacterCount = defaults.bool(forKey: Keys.showCharacterCount)
        } else {
            self.showCharacterCount = true
        }

        self.recentEmojis = defaults.stringArray(forKey: Keys.recentEmojis) ?? []
    }

    public func recordRecentEmoji(_ symbol: String, limit: Int = 16) {
        var updated = recentEmojis.filter { $0 != symbol }
        updated.insert(symbol, at: 0)
        if updated.count > limit {
            updated = Array(updated.prefix(limit))
        }
        recentEmojis = updated
    }

    public func addIgnoredBundleID(_ bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !ignoredBundleIDs.contains(where: { $0.lowercased() == trimmed.lowercased() }) else {
            return
        }
        ignoredBundleIDs.append(trimmed)
    }

    public func removeIgnoredBundleID(_ bundleID: String) {
        ignoredBundleIDs.removeAll { $0 == bundleID }
    }
}

import Foundation

public enum EmojiCategory: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case recent = "Recent"
    case smileys = "Smileys"
    case gestures = "Hands"
    case symbols = "Symbols"
    case macKeys = "Mac"
    case currency = "Math"
    case objects = "Tech"

    public var id: String { rawValue }
}

public struct EmojiEntry: Identifiable, Equatable, Hashable, Sendable {
    public let symbol: String
    public let name: String
    public let keywords: [String]
    public let category: EmojiCategory

    public var id: String { symbol }

    public init(symbol: String, name: String, keywords: [String], category: EmojiCategory) {
        self.symbol = symbol
        self.name = name
        self.keywords = keywords
        self.category = category
    }

    public func matches(_ loweredQuery: String) -> Bool {
        if symbol == loweredQuery { return true }
        if name.lowercased().contains(loweredQuery) { return true }
        return keywords.contains { $0.contains(loweredQuery) }
    }
}

public enum EmojiCatalog {
    public static let entries: [EmojiEntry] = [
        // Smileys & Reactions
        EmojiEntry(symbol: "😀", name: "Grinning Face", keywords: ["smile", "happy", "grin"], category: .smileys),
        EmojiEntry(symbol: "😃", name: "Big Smile", keywords: ["smile", "happy", "yay"], category: .smileys),
        EmojiEntry(symbol: "😄", name: "Happy Eyes", keywords: ["smile", "laugh", "joy"], category: .smileys),
        EmojiEntry(symbol: "😁", name: "Beaming Face", keywords: ["smile", "teeth", "happy"], category: .smileys),
        EmojiEntry(symbol: "😂", name: "Tears of Joy", keywords: ["laugh", "lol", "cry", "funny"], category: .smileys),
        EmojiEntry(symbol: "🤣", name: "ROFL", keywords: ["laugh", "rofl", "lol", "funny"], category: .smileys),
        EmojiEntry(symbol: "😊", name: "Smiling Blush", keywords: ["smile", "warm", "blush"], category: .smileys),
        EmojiEntry(symbol: "😉", name: "Wink", keywords: ["wink", "flirt", "joke"], category: .smileys),
        EmojiEntry(symbol: "😍", name: "Heart Eyes", keywords: ["love", "crush", "heart"], category: .smileys),
        EmojiEntry(symbol: "🥰", name: "Smiling Hearts", keywords: ["love", "adore", "cute"], category: .smileys),
        EmojiEntry(symbol: "😎", name: "Cool Sunglasses", keywords: ["cool", "sunglasses", "chill"], category: .smileys),
        EmojiEntry(symbol: "🤩", name: "Star Struck", keywords: ["wow", "amazing", "star"], category: .smileys),
        EmojiEntry(symbol: "🥳", name: "Party Face", keywords: ["party", "celebrate", "congrats"], category: .smileys),
        EmojiEntry(symbol: "🤔", name: "Thinking", keywords: ["think", "hmm", "wonder"], category: .smileys),
        EmojiEntry(symbol: "🤨", name: "Raised Eyebrow", keywords: ["doubt", "sus", "hmm"], category: .smileys),
        EmojiEntry(symbol: "🧐", name: "Monocle", keywords: ["inspect", "curious", "debug"], category: .smileys),
        EmojiEntry(symbol: "😅", name: "Relieved Sweat", keywords: ["phew", "nervous", "sweat"], category: .smileys),
        EmojiEntry(symbol: "🙃", name: "Upside Down", keywords: ["sarcasm", "silly", "fine"], category: .smileys),
        EmojiEntry(symbol: "😭", name: "Loudly Crying", keywords: ["cry", "sad", "sob"], category: .smileys),
        EmojiEntry(symbol: "😤", name: "Triumph Huff", keywords: ["angry", "frustrated", "huff"], category: .smileys),
        EmojiEntry(symbol: "🤯", name: "Mind Blown", keywords: ["mindblown", "shock", "wow"], category: .smileys),
        EmojiEntry(symbol: "🫡", name: "Salute", keywords: ["salute", "respect", "yes", "sir"], category: .smileys),
        EmojiEntry(symbol: "👀", name: "Eyes", keywords: ["look", "watch", "see", "review"], category: .smileys),
        EmojiEntry(symbol: "💯", name: "Hundred", keywords: ["100", "perfect", "agree"], category: .smileys),

        // Hands & Gestures
        EmojiEntry(symbol: "👍", name: "Thumbs Up", keywords: ["like", "ok", "yes", "good", "lgtm"], category: .gestures),
        EmojiEntry(symbol: "👎", name: "Thumbs Down", keywords: ["dislike", "no", "bad"], category: .gestures),
        EmojiEntry(symbol: "👏", name: "Clap", keywords: ["applause", "bravo", "congrats"], category: .gestures),
        EmojiEntry(symbol: "🙏", name: "Thank You", keywords: ["please", "thanks", "pray", "namaste"], category: .gestures),
        EmojiEntry(symbol: "🙌", name: "Raising Hands", keywords: ["hooray", "celebrate", "praise"], category: .gestures),
        EmojiEntry(symbol: "🤝", name: "Handshake", keywords: ["deal", "agree", "partner"], category: .gestures),
        EmojiEntry(symbol: "👌", name: "OK Hand", keywords: ["ok", "nice", "perfect"], category: .gestures),
        EmojiEntry(symbol: "✌️", name: "Peace", keywords: ["peace", "victory", "two"], category: .gestures),
        EmojiEntry(symbol: "🤞", name: "Crossed Fingers", keywords: ["luck", "hope", "wish"], category: .gestures),
        EmojiEntry(symbol: "🫶", name: "Heart Hands", keywords: ["love", "support", "thanks"], category: .gestures),
        EmojiEntry(symbol: "👋", name: "Wave", keywords: ["hi", "hello", "bye", "hey"], category: .gestures),
        EmojiEntry(symbol: "💪", name: "Flex Muscle", keywords: ["strong", "power", "gym"], category: .gestures),
        EmojiEntry(symbol: "☝️", name: "Point Up", keywords: ["this", "above", "one"], category: .gestures),
        EmojiEntry(symbol: "👉", name: "Point Right", keywords: ["right", "next", "here"], category: .gestures),
        EmojiEntry(symbol: "👈", name: "Point Left", keywords: ["left", "back", "prev"], category: .gestures),
        EmojiEntry(symbol: "🤷", name: "Shrug", keywords: ["shrug", "idk", "whatever"], category: .gestures),

        // Symbols, Status & Arrows
        EmojiEntry(symbol: "🔥", name: "Fire", keywords: ["fire", "hot", "lit", "trending"], category: .symbols),
        EmojiEntry(symbol: "✨", name: "Sparkles", keywords: ["sparkle", "new", "magic", "ai"], category: .symbols),
        EmojiEntry(symbol: "🚀", name: "Rocket", keywords: ["ship", "launch", "deploy", "fast"], category: .symbols),
        EmojiEntry(symbol: "❤️", name: "Red Heart", keywords: ["love", "heart", "like"], category: .symbols),
        EmojiEntry(symbol: "💚", name: "Green Heart", keywords: ["love", "heart", "green"], category: .symbols),
        EmojiEntry(symbol: "💙", name: "Blue Heart", keywords: ["love", "heart", "blue"], category: .symbols),
        EmojiEntry(symbol: "🎉", name: "Party Popper", keywords: ["party", "launch", "yay", "release"], category: .symbols),
        EmojiEntry(symbol: "⭐", name: "Star", keywords: ["star", "favorite", "rating"], category: .symbols),
        EmojiEntry(symbol: "💡", name: "Light Bulb", keywords: ["idea", "tip", "hint"], category: .symbols),
        EmojiEntry(symbol: "✅", name: "Check Mark", keywords: ["done", "yes", "check", "pass", "ok"], category: .symbols),
        EmojiEntry(symbol: "❌", name: "Cross Mark", keywords: ["no", "fail", "error", "wrong"], category: .symbols),
        EmojiEntry(symbol: "⚠️", name: "Warning", keywords: ["warn", "alert", "caution"], category: .symbols),
        EmojiEntry(symbol: "→", name: "Right Arrow", keywords: ["arrow", "right", "next", "to"], category: .symbols),
        EmojiEntry(symbol: "←", name: "Left Arrow", keywords: ["arrow", "left", "back", "from"], category: .symbols),
        EmojiEntry(symbol: "↑", name: "Up Arrow", keywords: ["arrow", "up"], category: .symbols),
        EmojiEntry(symbol: "↓", name: "Down Arrow", keywords: ["arrow", "down"], category: .symbols),
        EmojiEntry(symbol: "↔", name: "Left Right Arrow", keywords: ["arrow", "both", "sync"], category: .symbols),
        EmojiEntry(symbol: "⇒", name: "Double Arrow", keywords: ["arrow", "implies", "fat"], category: .symbols),
        EmojiEntry(symbol: "✓", name: "Simple Check", keywords: ["check", "tick", "done"], category: .symbols),
        EmojiEntry(symbol: "✗", name: "Simple Cross", keywords: ["cross", "x", "no"], category: .symbols),
        EmojiEntry(symbol: "•", name: "Bullet", keywords: ["bullet", "dot", "list"], category: .symbols),
        EmojiEntry(symbol: "—", name: "Em Dash", keywords: ["dash", "emdash", "hyphen"], category: .symbols),
        EmojiEntry(symbol: "…", name: "Ellipsis", keywords: ["dots", "ellipsis", "more"], category: .symbols),
        EmojiEntry(symbol: "·", name: "Middle Dot", keywords: ["dot", "separator", "interpunct"], category: .symbols),
        EmojiEntry(symbol: "©", name: "Copyright", keywords: ["copyright", "c", "legal"], category: .symbols),
        EmojiEntry(symbol: "®", name: "Registered", keywords: ["registered", "r", "legal"], category: .symbols),
        EmojiEntry(symbol: "™", name: "Trademark", keywords: ["trademark", "tm", "brand"], category: .symbols),
        EmojiEntry(symbol: "§", name: "Section", keywords: ["section", "law", "legal"], category: .symbols),
        EmojiEntry(symbol: "★", name: "Black Star", keywords: ["star", "rating", "filled"], category: .symbols),
        EmojiEntry(symbol: "☆", name: "Empty Star", keywords: ["star", "outline"], category: .symbols),
        EmojiEntry(symbol: "♥", name: "Heart Suit", keywords: ["heart", "love", "card"], category: .symbols),
        EmojiEntry(symbol: "⌘", name: "Command", keywords: ["cmd", "command", "mac", "apple"], category: .macKeys),

        // Mac Keyboard Glyphs
        EmojiEntry(symbol: "⌥", name: "Option", keywords: ["option", "alt", "mac"], category: .macKeys),
        EmojiEntry(symbol: "⇧", name: "Shift", keywords: ["shift", "mac", "key"], category: .macKeys),
        EmojiEntry(symbol: "⌃", name: "Control", keywords: ["ctrl", "control", "mac"], category: .macKeys),
        EmojiEntry(symbol: "⇪", name: "Caps Lock", keywords: ["caps", "capslock", "mac"], category: .macKeys),
        EmojiEntry(symbol: "↵", name: "Return", keywords: ["return", "enter", "key"], category: .macKeys),
        EmojiEntry(symbol: "⌫", name: "Delete", keywords: ["delete", "backspace", "key"], category: .macKeys),
        EmojiEntry(symbol: "⌦", name: "Forward Delete", keywords: ["forward", "delete", "key"], category: .macKeys),
        EmojiEntry(symbol: "⇥", name: "Tab", keywords: ["tab", "indent", "key"], category: .macKeys),
        EmojiEntry(symbol: "⎋", name: "Escape", keywords: ["esc", "escape", "key"], category: .macKeys),
        EmojiEntry(symbol: "␣", name: "Space", keywords: ["space", "spacebar", "key"], category: .macKeys),
        EmojiEntry(symbol: "", name: "Apple Logo", keywords: ["apple", "mac", "logo"], category: .macKeys),
        EmojiEntry(symbol: "fn", name: "Function Key", keywords: ["fn", "function", "mac"], category: .macKeys),

        // Currency & Math
        EmojiEntry(symbol: "₹", name: "Indian Rupee", keywords: ["rupee", "inr", "india", "money", "currency"], category: .currency),
        EmojiEntry(symbol: "$", name: "Dollar", keywords: ["dollar", "usd", "money", "currency"], category: .currency),
        EmojiEntry(symbol: "€", name: "Euro", keywords: ["euro", "eur", "money", "currency"], category: .currency),
        EmojiEntry(symbol: "£", name: "Pound", keywords: ["pound", "gbp", "money", "currency"], category: .currency),
        EmojiEntry(symbol: "¥", name: "Yen", keywords: ["yen", "jpy", "cny", "money", "currency"], category: .currency),
        EmojiEntry(symbol: "₿", name: "Bitcoin", keywords: ["bitcoin", "btc", "crypto"], category: .currency),
        EmojiEntry(symbol: "°", name: "Degree", keywords: ["degree", "temp", "angle"], category: .currency),
        EmojiEntry(symbol: "±", name: "Plus Minus", keywords: ["plus", "minus", "math"], category: .currency),
        EmojiEntry(symbol: "×", name: "Multiply", keywords: ["multiply", "times", "math"], category: .currency),
        EmojiEntry(symbol: "÷", name: "Divide", keywords: ["divide", "math"], category: .currency),
        EmojiEntry(symbol: "≠", name: "Not Equal", keywords: ["not", "equal", "math"], category: .currency),
        EmojiEntry(symbol: "≈", name: "Approximately", keywords: ["approx", "equal", "math"], category: .currency),
        EmojiEntry(symbol: "≤", name: "Less or Equal", keywords: ["less", "equal", "math"], category: .currency),
        EmojiEntry(symbol: "≥", name: "Greater or Equal", keywords: ["greater", "equal", "math"], category: .currency),
        EmojiEntry(symbol: "∞", name: "Infinity", keywords: ["infinity", "forever", "math"], category: .currency),
        EmojiEntry(symbol: "π", name: "Pi", keywords: ["pi", "greek", "math"], category: .currency),
        EmojiEntry(symbol: "∑", name: "Sigma Sum", keywords: ["sum", "sigma", "math"], category: .currency),
        EmojiEntry(symbol: "√", name: "Square Root", keywords: ["sqrt", "root", "math"], category: .currency),
        EmojiEntry(symbol: "Δ", name: "Delta", keywords: ["delta", "change", "math"], category: .currency),
        EmojiEntry(symbol: "λ", name: "Lambda", keywords: ["lambda", "function", "greek"], category: .currency),
        EmojiEntry(symbol: "Ω", name: "Omega", keywords: ["omega", "ohm", "greek"], category: .currency),
        EmojiEntry(symbol: "µ", name: "Micro", keywords: ["micro", "mu", "unit"], category: .currency),

        // Tech & Objects
        EmojiEntry(symbol: "💻", name: "Laptop", keywords: ["code", "dev", "computer", "mac"], category: .objects),
        EmojiEntry(symbol: "⚙️", name: "Gear", keywords: ["settings", "config", "gear"], category: .objects),
        EmojiEntry(symbol: "🐛", name: "Bug", keywords: ["bug", "fix", "issue", "debug"], category: .objects),
        EmojiEntry(symbol: "🛠️", name: "Tools", keywords: ["fix", "build", "tools", "refactor"], category: .objects),
        EmojiEntry(symbol: "📦", name: "Package", keywords: ["package", "release", "box", "dmg"], category: .objects),
        EmojiEntry(symbol: "📌", name: "Pushpin", keywords: ["pin", "save", "bookmark"], category: .objects),
        EmojiEntry(symbol: "📎", name: "Paperclip", keywords: ["attach", "file", "clip"], category: .objects),
        EmojiEntry(symbol: "📋", name: "Clipboard", keywords: ["clipboard", "copy", "paste"], category: .objects),
        EmojiEntry(symbol: "🔗", name: "Link", keywords: ["url", "link", "chain"], category: .objects),
        EmojiEntry(symbol: "🔒", name: "Locked", keywords: ["lock", "private", "secure", "privacy"], category: .objects),
        EmojiEntry(symbol: "🔑", name: "Key", keywords: ["key", "password", "auth", "token"], category: .objects),
        EmojiEntry(symbol: "⚡", name: "Lightning", keywords: ["fast", "zap", "power", "perf"], category: .objects),
        EmojiEntry(symbol: "🧠", name: "Brain", keywords: ["ai", "smart", "think", "ml"], category: .objects),
        EmojiEntry(symbol: "🎯", name: "Bullseye", keywords: ["goal", "target", "focus"], category: .objects),
        EmojiEntry(symbol: "☕", name: "Coffee", keywords: ["coffee", "cafe", "break", "java"], category: .objects),
        EmojiEntry(symbol: "📝", name: "Memo", keywords: ["note", "write", "docs", "readme"], category: .objects),
        EmojiEntry(symbol: "📅", name: "Calendar", keywords: ["date", "schedule", "meeting"], category: .objects),
        EmojiEntry(symbol: "🔔", name: "Bell", keywords: ["notify", "alert", "bell"], category: .objects),
        EmojiEntry(symbol: "🧪", name: "Test Tube", keywords: ["test", "experiment", "ci"], category: .objects),
        EmojiEntry(symbol: "🏆", name: "Trophy", keywords: ["win", "award", "best"], category: .objects)
    ]

    public static func entry(for symbol: String) -> EmojiEntry? {
        entries.first { $0.symbol == symbol }
    }

    public static func filtered(
        category: EmojiCategory,
        query: String,
        recentSymbols: [String]
    ) -> [EmojiEntry] {
        let base: [EmojiEntry]
        if category == .recent {
            base = recentSymbols.compactMap { entry(for: $0) }
        } else if category == .all {
            // Put recents first when browsing All without a search query
            let recentSet = Set(recentSymbols)
            let recents = recentSymbols.compactMap { entry(for: $0) }
            let rest = entries.filter { !recentSet.contains($0.symbol) }
            base = recents + rest
        } else {
            base = entries.filter { $0.category == category }
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return base }
        return base.filter { $0.matches(trimmed) }
    }
}

import Foundation
import CryptoKit

public enum ClipboardItemKind: String, Codable, Equatable, Sendable {
    case text
    case url
    case color
    case code
    case image
    case file
}

public struct RGBAColor: Codable, Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
        self.alpha = min(max(alpha, 0), 1)
    }
}

public struct ClipboardItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var kind: ClipboardItemKind
    public var text: String?
    public var imageFileName: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var filePaths: [String]?
    public var sourceAppName: String?
    public var sourceAppBundleID: String?
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var isPinned: Bool
    public var pinOrder: Int?
    public var contentHash: String
    public var detectedColor: RGBAColor?
    public var rtfDataBase64: String?

    public init(
        id: UUID = UUID(),
        kind: ClipboardItemKind,
        text: String? = nil,
        imageFileName: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        filePaths: [String]? = nil,
        sourceAppName: String? = nil,
        sourceAppBundleID: String? = nil,
        createdAt: Date = Date(),
        lastCopiedAt: Date = Date(),
        isPinned: Bool = false,
        pinOrder: Int? = nil,
        contentHash: String,
        detectedColor: RGBAColor? = nil,
        rtfDataBase64: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.text = text
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.filePaths = filePaths
        self.sourceAppName = sourceAppName
        self.sourceAppBundleID = sourceAppBundleID
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.isPinned = isPinned
        self.pinOrder = pinOrder
        self.contentHash = contentHash
        self.detectedColor = detectedColor
        self.rtfDataBase64 = rtfDataBase64
    }

    public var previewTitle: String {
        switch kind {
        case .image:
            if let w = imageWidth, let h = imageHeight {
                return "Image (\(w) × \(h))"
            }
            return "Image"
        case .file:
            guard let paths = filePaths, !paths.isEmpty else { return "Files" }
            let first = URL(fileURLWithPath: paths[0]).lastPathComponent
            if paths.count == 1 {
                return first
            }
            return "\(first) + \(paths.count - 1) more"
        case .text, .url, .color, .code:
            let raw = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if raw.isEmpty {
                return text ?? "(empty)"
            }
            return raw
        }
    }

    public var characterCount: Int {
        text?.count ?? 0
    }

    public var urlHost: String? {
        guard kind == .url, let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(string: trimmed)?.host
    }

    public static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256Hex(of string: String) -> String {
        sha256Hex(of: Data(string.utf8))
    }
}

public enum ContentDetector {
    public static func classifyText(_ rawText: String) -> (ClipboardItemKind, RGBAColor?) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return (.text, nil)
        }

        if let color = parseColor(trimmed) {
            return (.color, color)
        }

        if isSingleURL(trimmed) {
            return (.url, nil)
        }

        if looksLikeCode(trimmed) {
            return (.code, nil)
        }

        return (.text, nil)
    }

    public static func parseColor(_ input: String) -> RGBAColor? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= 48, !trimmed.contains("\n") else { return nil }

        // Hex colors: #RGB, #RGBA, #RRGGBB, #RRGGBBAA
        if trimmed.hasPrefix("#") {
            let hex = String(trimmed.dropFirst())
            guard hex.allSatisfy({ $0.isHexDigit }) else { return nil }
            switch hex.count {
            case 3:
                let chars = Array(hex)
                let r = Double(UInt8(String([chars[0], chars[0]]), radix: 16) ?? 0) / 255.0
                let g = Double(UInt8(String([chars[1], chars[1]]), radix: 16) ?? 0) / 255.0
                let b = Double(UInt8(String([chars[2], chars[2]]), radix: 16) ?? 0) / 255.0
                return RGBAColor(red: r, green: g, blue: b, alpha: 1.0)
            case 4:
                let chars = Array(hex)
                let r = Double(UInt8(String([chars[0], chars[0]]), radix: 16) ?? 0) / 255.0
                let g = Double(UInt8(String([chars[1], chars[1]]), radix: 16) ?? 0) / 255.0
                let b = Double(UInt8(String([chars[2], chars[2]]), radix: 16) ?? 0) / 255.0
                let a = Double(UInt8(String([chars[3], chars[3]]), radix: 16) ?? 255) / 255.0
                return RGBAColor(red: r, green: g, blue: b, alpha: a)
            case 6:
                guard let value = UInt32(hex, radix: 16) else { return nil }
                return RGBAColor(
                    red: Double((value >> 16) & 0xFF) / 255.0,
                    green: Double((value >> 8) & 0xFF) / 255.0,
                    blue: Double(value & 0xFF) / 255.0,
                    alpha: 1.0
                )
            case 8:
                guard let value = UInt32(hex, radix: 16) else { return nil }
                return RGBAColor(
                    red: Double((value >> 24) & 0xFF) / 255.0,
                    green: Double((value >> 16) & 0xFF) / 255.0,
                    blue: Double((value >> 8) & 0xFF) / 255.0,
                    alpha: Double(value & 0xFF) / 255.0
                )
            default:
                return nil
            }
        }

        // rgb(r, g, b) / rgba(r, g, b, a)
        let lower = trimmed.lowercased()
        if (lower.hasPrefix("rgb(") || lower.hasPrefix("rgba(")) && lower.hasSuffix(")") {
            let openIndex = lower.index(after: lower.firstIndex(of: "(")!)
            let closeIndex = lower.index(before: lower.endIndex)
            let inside = lower[openIndex..<closeIndex]
            let parts = inside.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 3 || parts.count == 4 else { return nil }
            guard let r = Double(parts[0]), let g = Double(parts[1]), let b = Double(parts[2]),
                  (0...255).contains(r), (0...255).contains(g), (0...255).contains(b) else {
                return nil
            }
            var a = 1.0
            if parts.count == 4 {
                guard let parsedA = Double(parts[3]), (0...1).contains(parsedA) else { return nil }
                a = parsedA
            }
            return RGBAColor(red: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        return nil
    }

    public static func isSingleURL(_ trimmed: String) -> Bool {
        guard !trimmed.contains(where: { $0.isWhitespace || $0.isNewline }) else { return false }
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              ["http", "https", "ftp", "mailto"].contains(scheme) else {
            return false
        }
        if scheme == "mailto" {
            return trimmed.contains("@")
        }
        guard let host = url.host, host.contains(".") || host == "localhost" else {
            return false
        }
        return true
    }

    public static func looksLikeCode(_ trimmed: String) -> Bool {
        let lines = trimmed.components(separatedBy: .newlines)
        guard lines.count >= 2 || trimmed.count >= 20 else { return false }

        let indicators = [
            "func ", "class ", "struct ", "enum ", "import ", "let ", "var ",
            "const ", "function ", "return ", "def ", "async ", "await ",
            "public ", "private ", "static ", "SELECT ", "FROM ", "WHERE ",
            "#!/", "git ", "curl ", "docker ", "npm ", "brew ", "swift ",
            "=>", "->", "==", "!=", "&&", "||"
        ]

        var score = 0
        for token in indicators where trimmed.contains(token) {
            score += 1
        }
        if trimmed.contains("{") && trimmed.contains("}") {
            score += 2
        }
        if trimmed.contains(";") && lines.count >= 2 {
            score += 1
        }
        if lines.count >= 2 && lines.dropFirst().contains(where: { $0.hasPrefix("  ") || $0.hasPrefix("\t") }) {
            score += 1
        }
        return score >= 2
    }
}

public enum RelativeTimeFormatter {
    public static func string(from date: Date, relativeTo now: Date = Date()) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 10 { return "now" }
        if seconds < 60 { return "\(seconds)s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h" }
        let days = hours / 24
        if days < 30 { return "\(days)d" }
        let months = days / 30
        if months < 12 { return "\(months)mo" }
        let years = months / 12
        return "\(years)y"
    }
}

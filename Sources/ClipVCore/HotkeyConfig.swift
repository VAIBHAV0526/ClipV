import Foundation

public struct HotkeyConfig: Codable, Equatable, Sendable {
    /// Carbon virtual key code (e.g., 9 = V, 8 = C).
    public var keyCode: UInt32
    /// Carbon modifier mask bitflags: cmdKey=256, shiftKey=512, optionKey=2048, controlKey=4096.
    public var carbonModifiers: UInt32

    public static let cmdMask: UInt32 = 256      // cmdKey (1 << 8)
    public static let shiftMask: UInt32 = 512    // shiftKey (1 << 9)
    public static let optionMask: UInt32 = 2048  // optionKey (1 << 11)
    public static let controlMask: UInt32 = 4096 // controlKey (1 << 12)

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers & (Self.cmdMask | Self.shiftMask | Self.optionMask | Self.controlMask)
    }

    public static let defaultHotkey = HotkeyConfig(keyCode: 9, carbonModifiers: cmdMask | shiftMask) // ⌘⇧V

    public static let presets: [(label: String, config: HotkeyConfig)] = [
        ("⇧⌘V", HotkeyConfig(keyCode: 9, carbonModifiers: cmdMask | shiftMask)),
        ("⌥⌘V", HotkeyConfig(keyCode: 9, carbonModifiers: optionMask | cmdMask)),
        ("⌃⇧V", HotkeyConfig(keyCode: 9, carbonModifiers: controlMask | shiftMask)),
        ("⌥V", HotkeyConfig(keyCode: 9, carbonModifiers: optionMask)),
        ("⇧⌘C", HotkeyConfig(keyCode: 8, carbonModifiers: cmdMask | shiftMask))
    ]

    public var isValid: Bool {
        carbonModifiers != 0
    }

    public var displayString: String {
        var result = ""
        if (carbonModifiers & Self.controlMask) != 0 { result += "⌃" }
        if (carbonModifiers & Self.optionMask) != 0 { result += "⌥" }
        if (carbonModifiers & Self.shiftMask) != 0 { result += "⇧" }
        if (carbonModifiers & Self.cmdMask) != 0 { result += "⌘" }
        result += Self.keyName(for: keyCode)
        return result
    }

    public static func keyName(for keyCode: UInt32) -> String {
        keyCodeNames[keyCode] ?? "Key\(keyCode)"
    }

    private static let keyCodeNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7",
        27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
        36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/",
        45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space", 50: "`", 51: "⌫"
    ]
}

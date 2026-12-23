import AppKit
import ApplicationServices
import Carbon
import ClipVCore

enum PasteService {
    static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    static func requestAccessibilityPermission() -> Bool {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Writes the clipboard item back to NSPasteboard.general and returns the new changeCount.
    static func writeToPasteboard(item: ClipboardItem, imageURL: URL?, plainText: Bool) -> Int {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.kind {
        case .image:
            if let imageURL, let image = NSImage(contentsOf: imageURL) {
                pasteboard.writeObjects([image])
            } else if let text = item.text {
                pasteboard.setString(text, forType: .string)
            }
        case .file:
            if let paths = item.filePaths, !paths.isEmpty {
                let urls = paths.map { URL(fileURLWithPath: $0) as NSURL }
                pasteboard.writeObjects(urls)
            } else if let text = item.text {
                pasteboard.setString(text, forType: .string)
            }
        case .text, .url, .color, .code:
            let text = item.text ?? ""
            if !plainText,
               let rtfBase64 = item.rtfDataBase64,
               let rtfData = Data(base64Encoded: rtfBase64) {
                pasteboard.setData(rtfData, forType: .rtf)
            }
            pasteboard.setString(text, forType: .string)
        }

        return pasteboard.changeCount
    }

    /// Synthesizes ⌘V into the currently focused app if Accessibility permission is granted.
    static func sendPasteKeystroke() -> Bool {
        guard hasAccessibilityPermission else { return false }

        let source = CGEventSource(stateID: .hidSystemState)
        let keyV = CGKeyCode(kVK_ANSI_V)

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: false) else {
            return false
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return true
    }

    /// Attempts to read the active text caret rect in AppKit bottom-left screen coordinates.
    static func activeCaretRectInAppKit() -> CGRect? {
        guard hasAccessibilityPermission else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedElementValue: AnyObject?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElementValue
        ) == .success,
        let element = focusedElementValue else {
            return nil
        }

        let axElement = element as! AXUIElement
        var selectedRangeValue: AnyObject?
        guard AXUIElementCopyAttributeValue(
            axElement,
            kAXSelectedTextRangeAttribute as CFString,
            &selectedRangeValue
        ) == .success,
        let rangeValue = selectedRangeValue else {
            return nil
        }

        var boundsValue: AnyObject?
        let boundsResult = AXUIElementCopyParameterizedAttributeValue(
            axElement,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeValue,
            &boundsValue
        )
        guard boundsResult == .success,
              let axBounds = boundsValue else {
            return nil
        }

        var quartzRect = CGRect.zero
        guard AXValueGetValue(axBounds as! AXValue, .cgRect, &quartzRect) else {
            return nil
        }

        // Convert Quartz (top-left of primary screen) to AppKit (bottom-left of primary screen).
        guard let primaryScreenHeight = NSScreen.screens.first?.frame.height else {
            return nil
        }
        guard quartzRect.width >= 0, quartzRect.height >= 0, quartzRect.origin.x > -10000 else {
            return nil
        }

        let appKitY = primaryScreenHeight - quartzRect.origin.y - quartzRect.height
        return CGRect(x: quartzRect.origin.x, y: appKitY, width: quartzRect.width, height: quartzRect.height)
    }
}

import Carbon
import Foundation
import ClipVCore

final class GlobalHotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let hotKeyID = EventHotKeyID(signature: OSType(0x434C5056), id: 1) // 'CLPV'
    private var onHotKeyPressed: (() -> Void)?

    private static weak var sharedInstance: GlobalHotKeyManager?

    init() {
        Self.sharedInstance = self
        installEventHandler()
    }

    deinit {
        unregister()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    @discardableResult
    func register(hotkey: HotkeyConfig, action: @escaping () -> Void) -> Bool {
        self.onHotKeyPressed = action
        unregister()

        guard hotkey.isValid else { return false }

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        if status == noErr, let ref {
            self.hotKeyRef = ref
            return true
        }
        return false
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var pressedID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &pressedID
            )
            guard err == noErr else { return OSStatus(eventNotHandledErr) }
            if pressedID.signature == OSType(0x434C5056) && pressedID.id == 1 {
                DispatchQueue.main.async {
                    GlobalHotKeyManager.sharedInstance?.onHotKeyPressed?()
                }
                return noErr
            }
            return OSStatus(eventNotHandledErr)
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
    }
}

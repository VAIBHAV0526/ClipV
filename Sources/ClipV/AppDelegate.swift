import AppKit
import SwiftUI
import ClipVCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private lazy var monitor = ClipboardMonitor(settings: settings)
    private let viewModel = PopupViewModel()
    private let settingsViewModel = SettingsViewModel()
    private let hotKeyManager = GlobalHotKeyManager()

    private var statusItem: NSStatusItem!
    private var panelController: PanelController!
    private var settingsWindow: NSWindow?
    private var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        panelController = PanelController(
            monitor: monitor,
            viewModel: viewModel,
            onSelectPaste: { [weak self] item, forcePlain in
                self?.handleSelectPaste(item: item, forcePlain: forcePlain)
            },
            onSelectPasteText: { [weak self] text in
                self?.handleSelectPasteText(text)
            },
            onOpenSettings: { [weak self] in
                self?.openSettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        setupMenuBarItem()
        monitor.start()

        let registered = registerHotKey(settings.hotkey)
        if !registered {
            // Fallback gracefully to ⌥⌘V if default hotkey conflicts
            let fallback = HotkeyConfig(keyCode: 9, carbonModifiers: HotkeyConfig.optionMask | HotkeyConfig.cmdMask)
            if registerHotKey(fallback) {
                settings.hotkey = fallback
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        hotKeyManager.unregister()
    }

    private func setupMenuBarItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "ClipV")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "ClipV — Clipboard History (\(settings.hotkey.displayString))"
        }

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let openItem = NSMenuItem(
            title: "Open Clipboard History (\(settings.hotkey.displayString))",
            action: #selector(togglePopupAction),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let pauseTitle = settings.isPaused ? "Resume Monitoring" : "Pause Monitoring"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(togglePauseAction), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let clearItem = NSMenuItem(title: "Clear Unpinned History", action: #selector(clearUnpinnedAction), keyEquivalent: "")
        clearItem.target = self
        clearItem.isEnabled = monitor.items.contains { !$0.isPinned }
        menu.addItem(clearItem)

        menu.addItem(.separator())

        let recentHeader = NSMenuItem(title: "Recent Clips", action: nil, keyEquivalent: "")
        recentHeader.isEnabled = false
        menu.addItem(recentHeader)

        let recents = Array(monitor.items.prefix(5))
        if recents.isEmpty {
            let emptyItem = NSMenuItem(title: "  No items yet", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for (idx, item) in recents.enumerated() {
                let raw = item.previewTitle.replacingOccurrences(of: "\n", with: " ")
                let clipped = raw.count > 38 ? String(raw.prefix(38)) + "…" : raw
                let prefix = item.isPinned ? "📌 " : ""
                let menuItem = NSMenuItem(
                    title: "\(prefix)\(clipped)",
                    action: #selector(copyRecentAction(_:)),
                    keyEquivalent: ""
                )
                menuItem.target = self
                menuItem.tag = idx
                menu.addItem(menuItem)
            }
        }

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: "Quit ClipV", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func togglePopupAction() {
        togglePopup()
    }

    @objc private func togglePauseAction() {
        monitor.togglePause()
    }

    @objc private func clearUnpinnedAction() {
        monitor.clearUnpinned()
    }

    @objc private func copyRecentAction(_ sender: NSMenuItem) {
        let idx = sender.tag
        guard idx >= 0, idx < monitor.items.count else { return }
        monitor.copyOnly(item: monitor.items[idx], plainText: false)
    }

    @objc private func openSettingsAction() {
        openSettings()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    @discardableResult
    private func registerHotKey(_ config: HotkeyConfig) -> Bool {
        let ok = hotKeyManager.register(hotkey: config) { [weak self] in
            Task { @MainActor [weak self] in
                self?.togglePopup()
            }
        }
        if ok {
            statusItem?.button?.toolTip = "ClipV — Clipboard History (\(config.displayString))"
        }
        return ok
    }

    private func togglePopup() {
        if panelController.isVisible {
            panelController.hide()
            return
        }

        let frontmost = NSWorkspace.shared.frontmostApplication
        if let ownID = Bundle.main.bundleIdentifier, frontmost?.bundleIdentifier != ownID {
            previousApp = frontmost
        } else if Bundle.main.bundleIdentifier == nil && frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }

        panelController.show()
    }

    private func handleSelectPaste(item: ClipboardItem, forcePlain: Bool) {
        let plain = forcePlain || settings.pasteAsPlainTextByDefault
        monitor.prepareForPaste(item: item, plainText: plain)
        dismissAndTriggerPaste()
    }

    private func handleSelectPasteText(_ text: String) {
        monitor.prepareTextForPaste(text)
        dismissAndTriggerPaste()
    }

    private func dismissAndTriggerPaste() {
        let targetApp = previousApp
        panelController.hide { [weak self] in
            guard let self else { return }
            if let targetApp, !targetApp.isTerminated {
                targetApp.activate(options: [])
            }

            if self.settings.autoPasteEnabled && PasteService.hasAccessibilityPermission {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    _ = PasteService.sendPasteKeystroke()
                }
            }
        }
    }

    func openSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let view = SettingsView(
            settings: settings,
            monitor: monitor,
            viewModel: settingsViewModel,
            onHotkeyChanged: { [weak self] config in
                self?.registerHotKey(config) ?? false
            }
        )

        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "ClipV Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.center()
        window.isReleasedWhenClosed = false
        self.settingsWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

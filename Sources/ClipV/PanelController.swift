import AppKit
import SwiftUI
import ClipVCore

final class ClipPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class VisualEffectBackgroundView: NSVisualEffectView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        material = .popover
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 16
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

@MainActor
final class PopupViewModel: ObservableObject {
    @Published var selectedTab: ClipVTab = .all {
        didSet {
            if selectedTab != oldValue {
                selectedIndex = 0
                selectedEmojiIndex = 0
                onFilterChanged?()
            }
        }
    }
    @Published var selectedEmojiCategory: EmojiCategory = .all {
        didSet {
            if selectedEmojiCategory != oldValue {
                selectedEmojiIndex = 0
            }
        }
    }
    @Published var searchQuery: String = "" {
        didSet {
            selectedIndex = 0
            selectedEmojiIndex = 0
            onFilterChanged?()
        }
    }
    @Published var selectedIndex: Int = 0
    @Published var selectedEmojiIndex: Int = 0
    @Published var hoveredID: UUID?
    @Published var draggingItemID: UUID?
    @Published var dropTargetItemID: UUID?
    @Published var searchFocusRequestID: Int = 0
    @Published var hasAccessibilityPermission: Bool = PasteService.hasAccessibilityPermission
    @Published var permissionBannerDismissed: Bool = false

    var onFilterChanged: (() -> Void)?

    func resetForOpen() {
        searchQuery = ""
        selectedTab = .all
        selectedIndex = 0
        selectedEmojiIndex = 0
        draggingItemID = nil
        dropTargetItemID = nil
        hasAccessibilityPermission = PasteService.hasAccessibilityPermission
        searchFocusRequestID += 1
    }

    func moveEmojiSelection(by delta: Int, count: Int) {
        guard count > 0 else { return }
        let next = min(max(selectedEmojiIndex + delta, 0), count - 1)
        selectedEmojiIndex = next
    }

    func clampSelection(count: Int) {
        if count <= 0 {
            selectedIndex = 0
        } else if selectedIndex >= count {
            selectedIndex = count - 1
        } else if selectedIndex < 0 {
            selectedIndex = 0
        }
    }

    func moveSelection(by delta: Int, count: Int) {
        guard count > 0 else { return }
        let next = (selectedIndex + delta + count) % count
        selectedIndex = next
    }

    func requestSearchFocus() {
        searchFocusRequestID += 1
    }
}

enum ClipVTab: String, CaseIterable, Identifiable {
    case all = "All"
    case pinned = "Pinned"
    case emoji = "Emoji"

    var id: String { rawValue }

    var next: ClipVTab {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .all }
        return all[(idx + 1) % all.count]
    }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: ClipPanel
    private let viewModel: PopupViewModel
    private let monitor: ClipboardMonitor
    private let onSelectPaste: (ClipboardItem, Bool) -> Void
    private let onSelectPasteText: (String) -> Void
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    private var keyMonitor: Any?
    private var globalClickMonitor: Any?
    private(set) var isVisible: Bool = false

    private let panelSize = NSSize(width: 404, height: 508)
    private let emojiColumns = 8

    init(
        monitor: ClipboardMonitor,
        viewModel: PopupViewModel,
        onSelectPaste: @escaping (ClipboardItem, Bool) -> Void,
        onSelectPasteText: @escaping (String) -> Void,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.monitor = monitor
        self.viewModel = viewModel
        self.onSelectPaste = onSelectPaste
        self.onSelectPasteText = onSelectPasteText
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit

        let rect = NSRect(origin: .zero, size: panelSize)
        self.panel = ClipPanel(
            contentRect: rect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()

        configurePanel()
    }

    private func configurePanel() {
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.delegate = self

        let visualEffect = VisualEffectBackgroundView(frame: NSRect(origin: .zero, size: panelSize))
        let rootView = ClipboardPopupView(
            monitor: monitor,
            viewModel: viewModel,
            onPaste: { [weak self] item, plain in
                self?.onSelectPaste(item, plain)
            },
            onPasteText: { [weak self] text in
                self?.onSelectPasteText(text)
            },
            onCopy: { [weak self] item, plain in
                self?.monitor.copyOnly(item: item, plainText: plain)
            },
            onClose: { [weak self] in
                self?.hide()
            },
            onOpenSettings: { [weak self] in
                self?.hide()
                self?.onOpenSettings()
            },
            onQuit: { [weak self] in
                self?.hide()
                self?.onQuit()
            }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        visualEffect.addSubview(hostingView)

        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: visualEffect.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor)
        ])

        panel.contentView = visualEffect
    }

    func show() {
        viewModel.resetForOpen()
        let origin = preferredOrigin()
        panel.setFrame(NSRect(origin: origin, size: panelSize), display: true)

        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        isVisible = true

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        installMonitors()
    }

    func hide(completion: (() -> Void)? = nil) {
        guard isVisible else {
            completion?()
            return
        }
        isVisible = false
        removeMonitors()

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.1
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.panel.orderOut(nil)
                completion?()
            }
        })
    }

    func windowDidResignKey(_ notification: Notification) {
        if isVisible {
            hide()
        }
    }

    private func preferredOrigin() -> NSPoint {
        let mouseLocation = NSEvent.mouseLocation
        let anchorPoint: NSPoint

        if let caretRect = PasteService.activeCaretRectInAppKit() {
            anchorPoint = NSPoint(x: caretRect.minX, y: caretRect.minY - 8)
        } else {
            anchorPoint = NSPoint(x: mouseLocation.x + 12, y: mouseLocation.y - 12)
        }

        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(anchorPoint) })
            ?? NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) })
            ?? NSScreen.main

        guard let visible = targetScreen?.visibleFrame else {
            return anchorPoint
        }

        let margin: CGFloat = 12
        var x = anchorPoint.x
        var y = anchorPoint.y - panelSize.height

        if x + panelSize.width > visible.maxX - margin {
            x = visible.maxX - panelSize.width - margin
        }
        if x < visible.minX + margin {
            x = visible.minX + margin
        }
        if y < visible.minY + margin {
            // Flip above anchor if near bottom edge
            y = min(anchorPoint.y + 24, visible.maxY - panelSize.height - margin)
        }
        if y + panelSize.height > visible.maxY - margin {
            y = visible.maxY - panelSize.height - margin
        }

        return NSPoint(x: round(x), y: round(y))
    }

    private func currentFilteredItems() -> [ClipboardItem] {
        let tab: ClipVTab = viewModel.selectedTab
        let coreTab: HistoryTab = (tab == .all) ? .all : .pinned
        return monitor.filtered(tab: coreTab, query: viewModel.searchQuery)
    }

    private func installMonitors() {
        removeMonitors()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            return self.handleKeyDown(event) ? nil : event
        }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isVisible else { return }
                let mouse = NSEvent.mouseLocation
                if !self.panel.frame.contains(mouse) {
                    self.hide()
                }
            }
        }
    }

    private func removeMonitors() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let items = currentFilteredItems()

        // Escape: clear search first if non-empty, otherwise close
        if event.keyCode == 53 {
            if !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
            } else {
                hide()
            }
            return true
        }

        // Tab cycles All -> Pinned -> Emoji
        if event.keyCode == 48 && flags.isEmpty {
            viewModel.selectedTab = viewModel.selectedTab.next
            return true
        }

        // ⌘F focus search
        if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "f" {
            viewModel.requestSearchFocus()
            return true
        }

        // ⌘, open settings
        if flags == .command && event.charactersIgnoringModifiers == "," {
            hide()
            onOpenSettings()
            return true
        }

        // Dedicated keyboard navigation for Emoji & Symbols tab
        if viewModel.selectedTab == .emoji {
            let emojis = EmojiCatalog.filtered(
                category: viewModel.selectedEmojiCategory,
                query: viewModel.searchQuery,
                recentSymbols: monitor.settings.recentEmojis
            )
            if event.keyCode == 123 { // Left arrow
                viewModel.moveEmojiSelection(by: -1, count: emojis.count)
                return true
            }
            if event.keyCode == 124 { // Right arrow
                viewModel.moveEmojiSelection(by: 1, count: emojis.count)
                return true
            }
            if event.keyCode == 126 { // Up arrow
                viewModel.moveEmojiSelection(by: -emojiColumns, count: emojis.count)
                return true
            }
            if event.keyCode == 125 { // Down arrow
                viewModel.moveEmojiSelection(by: emojiColumns, count: emojis.count)
                return true
            }
            if event.keyCode == 36 || event.keyCode == 76 { // Return pastes emoji/symbol
                guard !emojis.isEmpty else { return true }
                let idx = min(max(viewModel.selectedEmojiIndex, 0), emojis.count - 1)
                onSelectPasteText(emojis[idx].symbol)
                return true
            }
            if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "c" {
                if let fieldEditor = panel.firstResponder as? NSTextView, fieldEditor.selectedRange().length > 0 {
                    return false
                }
                guard !emojis.isEmpty else { return true }
                let idx = min(max(viewModel.selectedEmojiIndex, 0), emojis.count - 1)
                monitor.copyTextOnly(emojis[idx].symbol)
                return true
            }
            return false
        }

        // ⌥↑ / ⌥↓ reorder pinned item
        if flags == .option && (event.keyCode == 126 || event.keyCode == 125) {
            guard !items.isEmpty else { return true }
            let idx = min(max(viewModel.selectedIndex, 0), items.count - 1)
            let item = items[idx]
            if item.isPinned {
                let delta = (event.keyCode == 126) ? -1 : 1
                monitor.movePin(item: item, by: delta)
                let updated = currentFilteredItems()
                if let newIdx = updated.firstIndex(where: { $0.id == item.id }) {
                    viewModel.selectedIndex = newIdx
                }
            }
            return true
        }

        // Up / Down arrows (or Ctrl+P / Ctrl+N)
        if event.keyCode == 126 || (flags == .control && event.charactersIgnoringModifiers == "p") {
            viewModel.moveSelection(by: -1, count: items.count)
            return true
        }
        if event.keyCode == 125 || (flags == .control && event.charactersIgnoringModifiers == "n") {
            viewModel.moveSelection(by: 1, count: items.count)
            return true
        }

        // Return / Shift+Return -> Paste selected
        if event.keyCode == 36 || event.keyCode == 76 {
            guard !items.isEmpty else { return true }
            let idx = min(max(viewModel.selectedIndex, 0), items.count - 1)
            let forcePlain = flags.contains(.shift)
            onSelectPaste(items[idx], forcePlain)
            return true
        }

        // ⌘1–⌘9 quick paste
        if flags == .command, let chars = event.charactersIgnoringModifiers, let digit = Int(chars), (1...9).contains(digit) {
            let idx = digit - 1
            if idx < items.count {
                onSelectPaste(items[idx], false)
            }
            return true
        }

        // ⌘P toggle pin
        if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "p" {
            guard !items.isEmpty else { return true }
            let idx = min(max(viewModel.selectedIndex, 0), items.count - 1)
            monitor.togglePin(item: items[idx])
            return true
        }

        // ⌘C copy selected without pasting (only when search field isn't selecting text)
        if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "c" {
            if let fieldEditor = panel.firstResponder as? NSTextView, fieldEditor.selectedRange().length > 0 {
                return false
            }
            guard !items.isEmpty else { return true }
            let idx = min(max(viewModel.selectedIndex, 0), items.count - 1)
            monitor.copyOnly(item: items[idx], plainText: false)
            return true
        }

        // ⌘⌫ delete selected item
        if flags == .command && event.keyCode == 51 {
            guard !items.isEmpty else { return true }
            let idx = min(max(viewModel.selectedIndex, 0), items.count - 1)
            monitor.delete(item: items[idx])
            viewModel.clampSelection(count: currentFilteredItems().count)
            return true
        }

        return false
    }
}

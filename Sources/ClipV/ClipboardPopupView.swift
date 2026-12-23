import AppKit
import SwiftUI
import UniformTypeIdentifiers
import ClipVCore

struct ClipboardPopupView: View {
    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject var viewModel: PopupViewModel

    let onPaste: (ClipboardItem, Bool) -> Void
    let onPasteText: (String) -> Void
    let onCopy: (ClipboardItem, Bool) -> Void
    let onClose: () -> Void
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    @FocusState private var isSearchFocused: Bool

    private var filteredItems: [ClipboardItem] {
        let coreTab: HistoryTab = (viewModel.selectedTab == .pinned) ? .pinned : .all
        return monitor.filtered(tab: coreTab, query: viewModel.searchQuery)
    }

    private var filteredEmojis: [EmojiEntry] {
        EmojiCatalog.filtered(
            category: viewModel.selectedEmojiCategory,
            query: viewModel.searchQuery,
            recentSymbols: monitor.settings.recentEmojis
        )
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                searchBar
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)

                if monitor.settings.autoPasteEnabled && !viewModel.hasAccessibilityPermission && !viewModel.permissionBannerDismissed {
                    permissionBanner
                        .padding(.horizontal, 14)
                        .padding(.bottom, 8)
                }

                Divider()
                    .opacity(0.45)

                if viewModel.selectedTab == .emoji {
                    emojiPickerArea
                } else {
                    itemListArea
                }

                Divider()
                    .opacity(0.45)

                footerBar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            }

            if let toast = monitor.lastActionToast {
                toastPill(toast)
                    .padding(.bottom, 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.22, dampingFraction: 0.85), value: monitor.lastActionToast)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .onChange(of: viewModel.searchFocusRequestID) { _, _ in
            isSearchFocused = true
        }
        .onAppear {
            isSearchFocused = true
        }
    }

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.34, green: 0.42, blue: 0.98), Color(red: 0.16, green: 0.72, blue: 0.95)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 22, height: 22)
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                }

                Text("ClipV")
                    .font(.system(size: 13, weight: .semibold))
            }

            Spacer(minLength: 4)

            // Windows Win+V style segmented tabs: All | Pinned | Emoji
            HStack(spacing: 2) {
                ForEach(ClipVTab.allCases) { tab in
                    let isSelected = viewModel.selectedTab == tab
                    Button {
                        viewModel.selectedTab = tab
                    } label: {
                        HStack(spacing: 3.5) {
                            if tab == .emoji {
                                Text("☺")
                                    .font(.system(size: 11))
                            }
                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            if tab == .pinned && monitor.pinnedCount > 0 {
                                Text("\(monitor.pinnedCount)")
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 0.5)
                                    .background(
                                        Capsule()
                                            .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.08))
                                    )
                            }
                        }
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? Color.primary.opacity(0.11) : Color.clear)
                        )
                        .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )

            Spacer(minLength: 4)

            HStack(spacing: 1) {
                headerIconButton(
                    systemImage: monitor.settings.isPaused ? "play.fill" : "pause.fill",
                    tooltip: monitor.settings.isPaused ? "Resume monitoring" : "Pause monitoring",
                    tint: monitor.settings.isPaused ? .orange : .secondary
                ) {
                    monitor.togglePause()
                }

                headerIconButton(
                    systemImage: "trash",
                    tooltip: "Clear unpinned history",
                    tint: .secondary
                ) {
                    monitor.clearUnpinned()
                }

                headerIconButton(
                    systemImage: "gearshape",
                    tooltip: "Settings (⌘,)",
                    tint: .secondary
                ) {
                    onOpenSettings()
                }
            }
        }
    }

    private func headerIconButton(systemImage: String, tooltip: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .help(tooltip)
    }

    private var searchBar: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            TextField(
                viewModel.selectedTab == .emoji ? "Search emoji & symbols (e.g., arrow, cmd, rupee)…" : "Search clipboard history…",
                text: $viewModel.searchQuery
            )
            .textFieldStyle(.plain)
            .font(.system(size: 12.5))
            .focused($isSearchFocused)

            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            } else {
                Text(monitor.settings.hotkey.displayString)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.primary.opacity(0.06))
                    )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSearchFocused ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var permissionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "keyboard.badge.ellipsis")
                .font(.system(size: 12))
                .foregroundStyle(.orange)

            Text("Enable Accessibility for direct auto-paste")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button("Enable") {
                PasteService.requestAccessibilityPermission()
                PasteService.openAccessibilitySettings()
            }
            .font(.system(size: 10.5, weight: .semibold))
            .buttonStyle(.plain)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.orange.opacity(0.18)))
            .foregroundStyle(.orange)

            Button {
                viewModel.permissionBannerDismissed = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.orange.opacity(0.09))
        )
    }

    private var emojiPickerArea: some View {
        let emojis = filteredEmojis
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 8)

        return VStack(spacing: 0) {
            // Category pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(EmojiCategory.allCases) { category in
                        if category != .recent || !monitor.settings.recentEmojis.isEmpty {
                            let isSelected = viewModel.selectedEmojiCategory == category
                            Button {
                                viewModel.selectedEmojiCategory = category
                            } label: {
                                Text(category.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule()
                                            .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.05))
                                    )
                                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }

            Divider()
                .opacity(0.35)

            if emojis.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "face.smiling")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text(viewModel.selectedEmojiCategory == .recent ? "No recent emojis yet" : "No matching emoji or symbol")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 5) {
                            ForEach(Array(emojis.enumerated()), id: \.element.id) { index, entry in
                                let isSelected = index == viewModel.selectedEmojiIndex
                                Button {
                                    onPasteText(entry.symbol)
                                } label: {
                                    Text(entry.symbol)
                                        .font(.system(size: entry.symbol.count > 1 ? 12 : 20))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 36)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.03))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1.2)
                                        )
                                }
                                .buttonStyle(.plain)
                                .help(entry.name)
                                .id(entry.id)
                                .onHover { inside in
                                    if inside {
                                        viewModel.selectedEmojiIndex = index
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                    .onChange(of: viewModel.selectedEmojiIndex) { _, newIndex in
                        guard newIndex >= 0, newIndex < emojis.count else { return }
                        withAnimation(.easeOut(duration: 0.08)) {
                            proxy.scrollTo(emojis[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var itemListArea: some View {
        let items = filteredItems
        let canDragReorder = viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return Group {
            if items.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                let isSelected = index == viewModel.selectedIndex
                                let isDropTarget = viewModel.dropTargetItemID == item.id && item.isPinned
                                let row = ClipboardRowView(
                                    item: item,
                                    index: index,
                                    isSelected: isSelected,
                                    isHovered: viewModel.hoveredID == item.id,
                                    canReorder: item.isPinned && canDragReorder,
                                    showCharCount: monitor.settings.showCharacterCount,
                                    image: item.kind == .image ? monitor.image(for: item) : nil,
                                    onPaste: { plain in
                                        onPaste(item, plain)
                                    },
                                    onCopy: {
                                        onCopy(item, false)
                                    },
                                    onTogglePin: {
                                        monitor.togglePin(item: item)
                                    },
                                    onDelete: {
                                        monitor.delete(item: item)
                                        viewModel.clampSelection(count: filteredItems.count)
                                    }
                                )
                                .id(item.id)
                                .overlay(alignment: .top) {
                                    if isDropTarget {
                                        Capsule()
                                            .fill(Color.accentColor)
                                            .frame(height: 2.5)
                                            .padding(.horizontal, 4)
                                            .offset(y: -4)
                                    }
                                }
                                .onHover { inside in
                                    viewModel.hoveredID = inside ? item.id : (viewModel.hoveredID == item.id ? nil : viewModel.hoveredID)
                                    if inside {
                                        viewModel.selectedIndex = index
                                    }
                                }

                                if item.isPinned && canDragReorder {
                                    row
                                        .onDrag {
                                            viewModel.draggingItemID = item.id
                                            return NSItemProvider(object: item.id.uuidString as NSString)
                                        }
                                        .onDrop(
                                            of: [UTType.text],
                                            delegate: PinReorderDropDelegate(
                                                targetItem: item,
                                                viewModel: viewModel,
                                                monitor: monitor
                                            )
                                        )
                                } else {
                                    row
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                    .onChange(of: viewModel.selectedIndex) { _, newIndex in
                        guard newIndex >= 0, newIndex < items.count else { return }
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo(items[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: emptyStateIcon)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)

            Text(emptyStateTitle)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.secondary)

            Text(emptyStateSubtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyStateIcon: String {
        if !viewModel.searchQuery.isEmpty { return "magnifyingglass" }
        if viewModel.selectedTab == .pinned { return "pin.slash" }
        if monitor.settings.isPaused { return "pause.circle" }
        return "doc.on.clipboard"
    }

    private var emptyStateTitle: String {
        if !viewModel.searchQuery.isEmpty { return "No matching items" }
        if viewModel.selectedTab == .pinned { return "No pinned items yet" }
        if monitor.settings.isPaused { return "Clipboard monitoring paused" }
        return "Clipboard is empty"
    }

    private var emptyStateSubtitle: String {
        if !viewModel.searchQuery.isEmpty {
            return "Try another search term or press Esc to clear."
        }
        if viewModel.selectedTab == .pinned {
            return "Press ⌘P or click the pin icon on any item to keep it handy. Drag or press ⌥↑/↓ to reorder."
        }
        if monitor.settings.isPaused {
            return "Click the play icon above to resume capturing copies."
        }
        return "Copy text, links, colors, code, images, or files and they will appear here automatically."
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            if viewModel.selectedTab == .emoji {
                let emojis = filteredEmojis
                if !emojis.isEmpty {
                    let entry = emojis[min(max(viewModel.selectedEmojiIndex, 0), emojis.count - 1)]
                    Text("\(entry.symbol)  \(entry.name)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                keyHint("↵", "Paste")
                keyHint("⌘C", "Copy")
            } else {
                keyHint("↵", "Paste")
                keyHint("⇧↵", "Plain")
                if viewModel.selectedTab == .pinned {
                    keyHint("⌥↑↓", "Reorder")
                } else {
                    keyHint("⌘P", "Pin")
                }
                keyHint("Tab", "Tabs")
                Spacer(minLength: 0)
                if monitor.settings.isPaused {
                    Label("Paused", systemImage: "pause.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.orange)
                } else {
                    Text("\(filteredItems.count) item\(filteredItems.count == 1 ? "" : "s")")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private func keyHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .padding(.horizontal, 4)
                .padding(.vertical, 1.5)
                .background(RoundedRectangle(cornerRadius: 3.5).fill(Color.primary.opacity(0.08)))
                .foregroundStyle(.secondary)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
    }

    private func toastPill(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.78))
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 3)
            )
    }
}

private struct PinReorderDropDelegate: DropDelegate {
    let targetItem: ClipboardItem
    let viewModel: PopupViewModel
    let monitor: ClipboardMonitor

    func dropEntered(info: DropInfo) {
        guard let draggedID = viewModel.draggingItemID, draggedID != targetItem.id else { return }
        viewModel.dropTargetItemID = targetItem.id
    }

    func dropExited(info: DropInfo) {
        if viewModel.dropTargetItemID == targetItem.id {
            viewModel.dropTargetItemID = nil
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            viewModel.draggingItemID = nil
            viewModel.dropTargetItemID = nil
        }
        guard let draggedID = viewModel.draggingItemID, draggedID != targetItem.id else {
            return false
        }
        withAnimation(.easeOut(duration: 0.14)) {
            monitor.movePin(draggedID: draggedID, toPositionOf: targetItem.id)
        }
        return true
    }
}

private struct ClipboardRowView: View {
    let item: ClipboardItem
    let index: Int
    let isSelected: Bool
    let isHovered: Bool
    let canReorder: Bool
    let showCharCount: Bool
    let image: NSImage?
    let onPaste: (Bool) -> Void
    let onCopy: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button {
            onPaste(false)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                contentPreview

                HStack(spacing: 6) {
                    if canReorder && (isHovered || isSelected) {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .help("Drag to reorder pinned item (or ⌥↑/⌥↓)")
                    }

                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }

                    kindBadge

                    if let appName = item.sourceAppName, !appName.isEmpty {
                        Text(appName)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }

                    if showCharCount && item.kind != .image && item.kind != .file && item.characterCount > 0 {
                        Text("· \(item.characterCount) ch")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }

                    Spacer(minLength: 4)

                    if isHovered || isSelected {
                        actionButtons
                    } else {
                        HStack(spacing: 5) {
                            if index < 9 {
                                Text("⌘\(index + 1)")
                                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(.quaternary)
                            }
                            Text(RelativeTimeFormatter.string(from: item.lastCopiedAt))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
            .overlay(cardBorder)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(
                isSelected
                ? Color.accentColor.opacity(0.14)
                : (isHovered ? Color.primary.opacity(0.065) : Color.primary.opacity(0.035))
            )
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(
                isSelected
                ? Color.accentColor.opacity(0.55)
                : (item.isPinned ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.07)),
                lineWidth: isSelected ? 1.2 : 0.8
            )
    }

    @ViewBuilder
    private var contentPreview: some View {
        switch item.kind {
        case .color:
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(swatchColor)
                    .frame(width: 28, height: 28)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.2), lineWidth: 0.8)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.previewTitle)
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let c = item.detectedColor {
                        Text("RGB \(Int(round(c.red * 255))), \(Int(round(c.green * 255))), \(Int(round(c.blue * 255)))")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }

        case .url:
            VStack(alignment: .leading, spacing: 3) {
                if let host = item.urlHost {
                    HStack(spacing: 4) {
                        Image(systemName: "globe")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                        Text(host)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                Text(item.previewTitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }

        case .code:
            Text(item.previewTitle)
                .font(.system(size: 11.2, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

        case .image:
            VStack(alignment: .leading, spacing: 4) {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: 92, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.7)
                        )
                }
                Text(item.previewTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

        case .file:
            HStack(spacing: 9) {
                if let firstPath = item.filePaths?.first {
                    let icon = NSWorkspace.shared.icon(forFile: firstPath)
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 26, height: 26)
                } else {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.previewTitle)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let first = item.filePaths?.first {
                        Text(URL(fileURLWithPath: first).deletingLastPathComponent().path)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

        case .text:
            Text(item.previewTitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
    }

    private var swatchColor: Color {
        guard let c = item.detectedColor else { return .clear }
        return Color(red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
    }

    @ViewBuilder
    private var kindBadge: some View {
        switch item.kind {
        case .color:
            tagPill("Color", color: .pink)
        case .url:
            tagPill("Link", color: .blue)
        case .code:
            tagPill("Code", color: .purple)
        case .image:
            tagPill("Image", color: .teal)
        case .file:
            tagPill("File", color: .orange)
        case .text:
            EmptyView()
        }
    }

    private func tagPill(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Capsule().fill(color.opacity(0.14)))
    }

    private var actionButtons: some View {
        HStack(spacing: 4) {
            rowAction(
                icon: item.isPinned ? "pin.slash.fill" : "pin",
                help: item.isPinned ? "Unpin (⌘P)" : "Pin (⌘P)",
                tint: item.isPinned ? Color.accentColor : .secondary,
                action: onTogglePin
            )
            if item.kind == .text || item.kind == .code || item.kind == .url || item.kind == .color {
                rowAction(
                    icon: "textformat",
                    help: "Paste as plain text (⇧↵)",
                    tint: .secondary
                ) {
                    onPaste(true)
                }
            }
            rowAction(
                icon: "doc.on.doc",
                help: "Copy only (⌘C)",
                tint: .secondary,
                action: onCopy
            )
            rowAction(
                icon: "trash",
                help: "Delete (⌘⌫)",
                tint: .red.opacity(0.85),
                action: onDelete
            )
        }
    }

    private func rowAction(icon: String, help: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

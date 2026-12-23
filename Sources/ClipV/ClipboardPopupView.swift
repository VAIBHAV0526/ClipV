import AppKit
import SwiftUI
import ClipVCore

struct ClipboardPopupView: View {
    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject var viewModel: PopupViewModel

    let onPaste: (ClipboardItem, Bool) -> Void
    let onCopy: (ClipboardItem, Bool) -> Void
    let onClose: () -> Void
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    @FocusState private var isSearchFocused: Bool

    private var filteredItems: [ClipboardItem] {
        let coreTab: HistoryTab = (viewModel.selectedTab == .all) ? .all : .pinned
        return monitor.filtered(tab: coreTab, query: viewModel.searchQuery)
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

                itemListArea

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
        HStack(spacing: 8) {
            HStack(spacing: 6) {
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
                    .font(.system(size: 13.5, weight: .semibold))
            }

            Spacer(minLength: 4)

            // Windows Win+V style segmented tabs
            HStack(spacing: 2) {
                ForEach(ClipVTab.allCases) { tab in
                    let isSelected = viewModel.selectedTab == tab
                    Button {
                        viewModel.selectedTab = tab
                    } label: {
                        HStack(spacing: 4) {
                            Text(tab.rawValue)
                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            if tab == .pinned && monitor.pinnedCount > 0 {
                                Text("\(monitor.pinnedCount)")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(
                                        Capsule()
                                            .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.08))
                                    )
                            }
                        }
                        .padding(.horizontal, 9)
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

            HStack(spacing: 2) {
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
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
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

            TextField("Search clipboard history…", text: $viewModel.searchQuery)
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

    private var itemListArea: some View {
        let items = filteredItems
        return Group {
            if items.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                let isSelected = index == viewModel.selectedIndex
                                ClipboardRowView(
                                    item: item,
                                    index: index,
                                    isSelected: isSelected,
                                    isHovered: viewModel.hoveredID == item.id,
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
                                .onHover { inside in
                                    viewModel.hoveredID = inside ? item.id : (viewModel.hoveredID == item.id ? nil : viewModel.hoveredID)
                                    if inside {
                                        viewModel.selectedIndex = index
                                    }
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
            return "Press ⌘P or click the pin icon on any item to keep it handy."
        }
        if monitor.settings.isPaused {
            return "Click the play icon above to resume capturing copies."
        }
        return "Copy text, links, colors, code, images, or files and they will appear here automatically."
    }

    private var footerBar: some View {
        HStack(spacing: 9) {
            keyHint("↵", "Paste")
            keyHint("⇧↵", "Plain")
            keyHint("⌘P", "Pin")
            keyHint("⌘⌫", "Del")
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

private struct ClipboardRowView: View {
    let item: ClipboardItem
    let index: Int
    let isSelected: Bool
    let isHovered: Bool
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

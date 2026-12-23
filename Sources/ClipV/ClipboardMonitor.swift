import AppKit
import Combine
import ClipVCore

@MainActor
final class ClipboardMonitor: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []
    @Published private(set) var lastActionToast: String?

    let store: HistoryStore
    let settings: AppSettings

    private let pasteboard = NSPasteboard.general
    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoredSelfChangeCount: Int?
    private var toastResetTask: Task<Void, Never>?
    private var imageCache = NSCache<NSString, NSImage>()

    private let maxImageBytes = 20 * 1024 * 1024 // 20 MB guard
    private let maxImageDimension: CGFloat = 1800

    init(store: HistoryStore = HistoryStore(storageDirectory: HistoryStore.defaultStorageDirectory), settings: AppSettings) {
        self.store = store
        self.settings = settings
        self.lastChangeCount = pasteboard.changeCount
        self.imageCache.countLimit = 48

        if settings.persistHistory {
            store.load()
        }
        items = store.items
    }

    func start() {
        stop()
        lastChangeCount = pasteboard.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkPasteboard()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func togglePause() {
        settings.isPaused.toggle()
        showToast(settings.isPaused ? "Monitoring paused" : "Monitoring resumed")
    }

    func filtered(tab: HistoryTab, query: String) -> [ClipboardItem] {
        store.filtered(tab: tab, query: query)
    }

    var pinnedCount: Int {
        store.pinnedCount
    }

    func image(for item: ClipboardItem) -> NSImage? {
        guard let fileName = item.imageFileName else { return nil }
        let key = fileName as NSString
        if let cached = imageCache.object(forKey: key) {
            return cached
        }
        let url = store.imageURL(for: fileName)
        guard let loaded = NSImage(contentsOf: url) else { return nil }
        imageCache.setObject(loaded, forKey: key)
        return loaded
    }

    func togglePin(item: ClipboardItem) {
        let wasPinned = item.isPinned
        store.togglePin(id: item.id, persistToDisk: settings.persistHistory)
        syncItems()
        showToast(wasPinned ? "Unpinned" : "Pinned")
    }

    func movePin(item: ClipboardItem, by delta: Int) {
        guard item.isPinned else { return }
        store.movePin(id: item.id, by: delta, persistToDisk: settings.persistHistory)
        syncItems()
    }

    func movePin(draggedID: UUID, toPositionOf targetID: UUID) {
        store.movePin(id: draggedID, toPositionOf: targetID, persistToDisk: settings.persistHistory)
        syncItems()
    }

    func copyTextOnly(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let newCount = pasteboard.changeCount
        ignoredSelfChangeCount = newCount
        lastChangeCount = newCount
        settings.recordRecentEmoji(text)
        showToast("Copied \(text)")
    }

    func prepareTextForPaste(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let newCount = pasteboard.changeCount
        ignoredSelfChangeCount = newCount
        lastChangeCount = newCount
        settings.recordRecentEmoji(text)
    }

    func delete(item: ClipboardItem) {
        if let name = item.imageFileName {
            imageCache.removeObject(forKey: name as NSString)
        }
        store.delete(id: item.id, persistToDisk: settings.persistHistory)
        syncItems()
    }

    func clearUnpinned() {
        store.clearUnpinned(persistToDisk: settings.persistHistory)
        syncItems()
        showToast("Cleared unpinned history")
    }

    func clearAll() {
        imageCache.removeAllObjects()
        store.clearAll(persistToDisk: settings.persistHistory)
        syncItems()
        showToast("Cleared all history")
    }

    func copyOnly(item: ClipboardItem, plainText: Bool) {
        let imageURL = item.imageFileName.map { store.imageURL(for: $0) }
        let newCount = PasteService.writeToPasteboard(item: item, imageURL: imageURL, plainText: plainText)
        ignoredSelfChangeCount = newCount
        lastChangeCount = newCount
        store.markCopied(id: item.id, persistToDisk: settings.persistHistory)
        syncItems()
        showToast(plainText ? "Copied as plain text" : "Copied to clipboard")
    }

    func prepareForPaste(item: ClipboardItem, plainText: Bool) {
        let imageURL = item.imageFileName.map { store.imageURL(for: $0) }
        let newCount = PasteService.writeToPasteboard(item: item, imageURL: imageURL, plainText: plainText)
        ignoredSelfChangeCount = newCount
        lastChangeCount = newCount
        store.markCopied(id: item.id, persistToDisk: settings.persistHistory)
        syncItems()
    }

    func showToast(_ message: String) {
        lastActionToast = message
        toastResetTask?.cancel()
        toastResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            self?.lastActionToast = nil
        }
    }

    private func syncItems() {
        items = store.items
    }

    private func checkPasteboard() {
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if let selfCount = ignoredSelfChangeCount, selfCount == currentCount {
            ignoredSelfChangeCount = nil
            return
        }

        guard !settings.isPaused else { return }

        // Check pasteboard markers for concealed/password/transient content
        let types = pasteboard.types?.map(\.rawValue) ?? []
        if PrivacyFilter.containsSensitiveType(types) {
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication
        let sourceBundleID = frontApp?.bundleIdentifier
        let sourceName = frontApp?.localizedName

        // Do not record copies originating from ClipV itself or ignored apps
        if let ownID = Bundle.main.bundleIdentifier, sourceBundleID == ownID {
            return
        }
        if PrivacyFilter.isIgnoredApp(bundleID: sourceBundleID, ignoredList: settings.ignoredBundleIDs) {
            return
        }

        // 1) File URLs copied in Finder
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            let paths = urls.map(\.path).sorted()
            let hash = ClipboardItem.sha256Hex(of: "file:" + paths.joined(separator: "\n"))
            let item = ClipboardItem(
                kind: .file,
                text: paths.map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", "),
                filePaths: paths,
                sourceAppName: sourceName,
                sourceAppBundleID: sourceBundleID,
                contentHash: hash
            )
            store.add(item, maxItems: settings.maxHistoryItems, persistToDisk: settings.persistHistory)
            syncItems()
            return
        }

        // 2) Images (screenshots, copied pictures)
        if let image = readPasteboardImage() {
            if let pngData = normalizedPNGData(from: image), pngData.count <= maxImageBytes {
                let hash = ClipboardItem.sha256Hex(of: pngData)
                let dims = pixelDimensions(of: image)
                do {
                    let fileName = try store.saveImageData(pngData)
                    let item = ClipboardItem(
                        kind: .image,
                        imageFileName: fileName,
                        imageWidth: dims.width,
                        imageHeight: dims.height,
                        sourceAppName: sourceName,
                        sourceAppBundleID: sourceBundleID,
                        contentHash: hash
                    )
                    store.add(item, maxItems: settings.maxHistoryItems, persistToDisk: settings.persistHistory)
                    syncItems()
                } catch {
                    // Ignore disk save errors gracefully.
                }
            }
            return
        }

        // 3) Text / Rich Text / URLs / Colors / Code
        if let rawText = pasteboard.string(forType: .string),
           !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // Avoid saving absurdly huge text blobs (> 2 MB)
            guard rawText.utf8.count <= 2 * 1024 * 1024 else { return }

            let (kind, color) = ContentDetector.classifyText(rawText)
            let hash = ClipboardItem.sha256Hex(of: "text:" + rawText)

            var rtfBase64: String?
            if let rtf = pasteboard.data(forType: .rtf), rtf.count <= 256 * 1024 {
                rtfBase64 = rtf.base64EncodedString()
            }

            let item = ClipboardItem(
                kind: kind,
                text: rawText,
                sourceAppName: sourceName,
                sourceAppBundleID: sourceBundleID,
                contentHash: hash,
                detectedColor: color,
                rtfDataBase64: rtfBase64
            )
            store.add(item, maxItems: settings.maxHistoryItems, persistToDisk: settings.persistHistory)
            syncItems()
        }
    }

    private func readPasteboardImage() -> NSImage? {
        // Avoid treating plain text with tiny Finder icons as images.
        let hasPlainText = pasteboard.string(forType: .string) != nil
        let imageTypes: [NSPasteboard.PasteboardType] = [.png, .tiff]
        let hasExplicitImage = imageTypes.contains { pasteboard.types?.contains($0) == true }
        guard hasExplicitImage else { return nil }
        if hasPlainText && pasteboard.data(forType: .png) == nil {
            return nil
        }

        if let data = pasteboard.data(forType: .png), let img = NSImage(data: data) {
            return img
        }
        if let data = pasteboard.data(forType: .tiff), let img = NSImage(data: data) {
            return img
        }
        return nil
    }

    private func pixelDimensions(of image: NSImage) -> (width: Int, height: Int) {
        if let rep = image.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            return (rep.pixelsWide, rep.pixelsHigh)
        }
        return (Int(image.size.width), Int(image.size.height))
    }

    private func normalizedPNGData(from image: NSImage) -> Data? {
        let dims = pixelDimensions(of: image)
        let width = CGFloat(dims.width)
        let height = CGFloat(dims.height)
        guard width > 0, height > 0 else { return nil }

        let targetSize: NSSize
        let maxSide = max(width, height)
        if maxSide > maxImageDimension {
            let scale = maxImageDimension / maxSide
            targetSize = NSSize(width: floor(width * scale), height: floor(height * scale))
        } else {
            targetSize = NSSize(width: width, height: height)
        }

        let targetWidth = max(1, Int(targetSize.width))
        let targetHeight = max(1, Int(targetSize.height))

        guard let bitmapRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetWidth,
            pixelsHigh: targetHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }

        bitmapRep.size = NSSize(width: targetWidth, height: targetHeight)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmapRep)
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: NSRect(origin: .zero, size: NSSize(width: targetWidth, height: targetHeight)))
        NSGraphicsContext.restoreGraphicsState()

        return bitmapRep.representation(using: .png, properties: [:])
    }
}

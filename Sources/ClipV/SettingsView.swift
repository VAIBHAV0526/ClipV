import AppKit
import Carbon
import SwiftUI
import ClipVCore

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var launchAtLogin = LaunchAtLoginManager.isEnabled
    @Published var newBundleID = ""
    @Published var isRecordingHotkey = false
    @Published var hotkeyError: String?
    @Published var accessibilityGranted = PasteService.hasAccessibilityPermission

    func refresh() {
        accessibilityGranted = PasteService.hasAccessibilityPermission
        launchAtLogin = LaunchAtLoginManager.isEnabled
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject var viewModel: SettingsViewModel
    let onHotkeyChanged: (HotkeyConfig) -> Bool

    var body: some View {
        TabView {
            generalTab
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            shortcutTab
                .tabItem {
                    Label("Shortcut", systemImage: "command")
                }

            privacyTab
                .tabItem {
                    Label("Privacy", systemImage: "hand.raised")
                }

            aboutTab
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
        }
        .frame(width: 470, height: 340)
        .padding(8)
        .onAppear {
            viewModel.refresh()
        }
    }

    private var generalTab: some View {
        Form {
            Section("History") {
                Picker("Maximum unpinned items", selection: $settings.maxHistoryItems) {
                    Text("25 items").tag(25)
                    Text("50 items").tag(50)
                    Text("100 items").tag(100)
                    Text("250 items").tag(250)
                    Text("500 items").tag(500)
                }

                Toggle("Save history across restarts", isOn: $settings.persistHistory)
                Toggle("Show character count on text items", isOn: $settings.showCharacterCount)
            }

            Section("Behavior") {
                Toggle("Paste as plain text by default", isOn: $settings.pasteAsPlainTextByDefault)
                Toggle("Auto-paste into active app", isOn: $settings.autoPasteEnabled)

                if LaunchAtLoginManager.isSupported {
                    Toggle("Launch ClipV at login", isOn: $viewModel.launchAtLogin)
                        .onChange(of: viewModel.launchAtLogin) { _, newValue in
                            LaunchAtLoginManager.setEnabled(newValue)
                        }
                }
            }

            Section("Accessibility Permission") {
                HStack {
                    Image(systemName: viewModel.accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(viewModel.accessibilityGranted ? .green : .orange)
                    Text(viewModel.accessibilityGranted
                         ? "Granted — direct auto-paste & caret positioning enabled."
                         : "Not granted — items copy to clipboard instead of auto-pasting.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !viewModel.accessibilityGranted {
                        Button("Grant…") {
                            PasteService.requestAccessibilityPermission()
                            PasteService.openAccessibilitySettings()
                        }
                    }
                    Button("Refresh") {
                        viewModel.accessibilityGranted = PasteService.hasAccessibilityPermission
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var shortcutTab: some View {
        Form {
            Section("Global Hotkey (Windows Win+V equivalent)") {
                HStack {
                    Text("Open clipboard history")
                    Spacer()
                    Button {
                        viewModel.isRecordingHotkey.toggle()
                        viewModel.hotkeyError = nil
                    } label: {
                        Text(viewModel.isRecordingHotkey ? "Press shortcut…" : settings.hotkey.displayString)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .frame(minWidth: 110)
                            .padding(.vertical, 4)
                    }
                    .tint(viewModel.isRecordingHotkey ? .accentColor : nil)
                }

                if viewModel.isRecordingHotkey {
                    Text("Hold at least one modifier (⌘, ⌥, ⌃, or ⇧) and press a key. Press Esc to cancel.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let hotkeyError = viewModel.hotkeyError {
                    Text(hotkeyError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Quick Presets") {
                HStack(spacing: 8) {
                    ForEach(HotkeyConfig.presets, id: \.label) { preset in
                        Button {
                            applyHotkey(preset.config)
                        } label: {
                            Text(preset.label)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(settings.hotkey == preset.config ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .background(
            HotkeyRecorderBridge(isRecording: $viewModel.isRecordingHotkey) { recorded in
                applyHotkey(recorded)
            }
        )
    }

    private var privacyTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ClipV automatically ignores concealed & password-manager pasteboard entries (1Password, Bitwarden, Keychain, Apple Passwords).")
                .font(.callout)
                .foregroundStyle(.secondary)

            HStack {
                TextField("Add bundle ID (e.g., com.apple.Terminal)", text: $viewModel.newBundleID)
                    .textFieldStyle(.roundedBorder)
                Button("Add") {
                    settings.addIgnoredBundleID(viewModel.newBundleID)
                    viewModel.newBundleID = ""
                }
                .disabled(viewModel.newBundleID.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            List {
                ForEach(settings.ignoredBundleIDs, id: \.self) { bundleID in
                    HStack {
                        Text(bundleID)
                            .font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Button {
                            settings.removeIgnoredBundleID(bundleID)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 165)

            HStack {
                Button("Clear Unpinned") {
                    monitor.clearUnpinned()
                }
                Button("Clear All History", role: .destructive) {
                    monitor.clearAll()
                }
                Spacer()
                Text("100% local · No network access")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(16)
    }

    private var aboutTab: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.34, green: 0.42, blue: 0.98), Color(red: 0.16, green: 0.72, blue: 0.95)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)
                    .shadow(color: Color.accentColor.opacity(0.3), radius: 10, y: 4)
                Image(systemName: "doc.on.clipboard.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
            }

            Text("ClipV")
                .font(.title2.bold())

            Text("Windows Win+V style clipboard history for macOS")
                .font(.callout)
                .foregroundStyle(.secondary)

            Text("Version 1.1.0 · Open Source (MIT)")
                .font(.caption)
                .foregroundStyle(.tertiary)

            HStack(spacing: 14) {
                if let url = URL(string: "https://github.com/VAIBHAV0526/ClipV") {
                    Link("GitHub Repository", destination: url)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func applyHotkey(_ config: HotkeyConfig) {
        if onHotkeyChanged(config) {
            settings.hotkey = config
            viewModel.hotkeyError = nil
        } else {
            viewModel.hotkeyError = "Could not register \(config.displayString). It may be in use by macOS or another app."
        }
        viewModel.isRecordingHotkey = false
    }
}

private struct HotkeyRecorderBridge: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onRecord: (HotkeyConfig) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.updateMonitoring(isRecording: isRecording)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.updateMonitoring(isRecording: isRecording)
    }

    final class Coordinator {
        var parent: HotkeyRecorderBridge
        private var monitor: Any?

        init(parent: HotkeyRecorderBridge) {
            self.parent = parent
        }

        deinit {
            stop()
        }

        func updateMonitoring(isRecording: Bool) {
            if isRecording {
                start()
            } else {
                stop()
            }
        }

        private func start() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.parent.isRecording else { return event }

                // Escape cancels recording
                if event.keyCode == 53 {
                    self.parent.isRecording = false
                    return nil
                }

                let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
                var carbonMods: UInt32 = 0
                if flags.contains(.command) { carbonMods |= HotkeyConfig.cmdMask }
                if flags.contains(.shift) { carbonMods |= HotkeyConfig.shiftMask }
                if flags.contains(.option) { carbonMods |= HotkeyConfig.optionMask }
                if flags.contains(.control) { carbonMods |= HotkeyConfig.controlMask }

                guard carbonMods != 0 else { return nil }

                let config = HotkeyConfig(keyCode: UInt32(event.keyCode), carbonModifiers: carbonMods)
                self.parent.onRecord(config)
                return nil
            }
        }

        private func stop() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}

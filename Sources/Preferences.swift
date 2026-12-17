import AppKit
import SwiftUI
import Combine
import ServiceManagement

@MainActor
final class PreferencesWindowController {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: PreferencesView()))
            w.title = "CopyPaste Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct PreferencesView: View {
    @ObservedObject private var settings = Settings.shared
    @ObservedObject private var store = ClipboardStore.shared
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var trusted = AXIsProcessTrusted()
    @State private var confirmClear = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Shortcuts") {
                HStack {
                    Text("Open history")
                    Spacer()
                    HotKeyRecorder(hotKey: $settings.hotKey)
                }
                Toggle("⌥ Option + right-click opens the history", isOn: $settings.optionRightClick)
            }

            Section("Behavior") {
                Toggle("Paste automatically when picking an item", isOn: $settings.autoPaste)
                Picker("Items to keep", selection: $settings.maxItems) {
                    ForEach([50, 100, 200, 500, 1000], id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section {
                HStack {
                    Label(trusted ? "Accessibility access granted" : "Accessibility access missing",
                          systemImage: trusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(trusted ? .green : .orange)
                    Spacer()
                    if !trusted {
                        Button("Open Settings") { PasteService.openAccessibilitySettings() }
                    }
                }
            } header: {
                Text("Permissions")
            } footer: {
                Text("Needed for auto-paste and ⌥ + right-click. Without it, picking an item only copies it and you paste with ⌘V yourself.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Data") {
                HStack {
                    Text("\(store.items.count) items stored")
                    Spacer()
                    Button("Clear History…", role: .destructive) { confirmClear = true }
                }
                Button("Show Data Folder") { NSWorkspace.shared.open(store.baseDir) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(tick) { _ in
            trusted = AXIsProcessTrusted()
            RightClickTap.shared.sync()
        }
        .confirmationDialog("Clear the history?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) { store.clear() }
        } message: {
            Text("All items except pinned ones will be deleted. This cannot be undone.")
        }
    }
}

/// Button that records a shortcut: click it, then press the combination (Esc cancels).
struct HotKeyRecorder: View {
    @Binding var hotKey: HotKey
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button(recording ? "Press shortcut…" : hotKey.display) {
            recording ? stop() : start()
        }
        .frame(minWidth: 130)
        .onDisappear { if recording { stop() } }
    }

    private func start() {
        recording = true
        HotKeyManager.shared.unregister()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil } // esc
            let flags = e.modifierFlags.intersection([.command, .option, .control, .shift])
            // Require ⌘, ⌥ or ⌃ so plain keys are never stolen.
            guard !flags.subtracting(.shift).isEmpty else { NSSound.beep(); return nil }
            hotKey = HotKey(keyCode: UInt32(e.keyCode),
                            carbonModifiers: HotKey.carbonModifiers(from: flags),
                            display: HotKey.symbols(for: flags) + HotKey.keyName(for: e))
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        HotKeyManager.shared.register(Settings.shared.hotKey)
    }
}

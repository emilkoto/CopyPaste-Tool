import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let store = ClipboardStore.shared
    private let settings = Settings.shared
    private let panel = HistoryPanelController()
    private let prefs = PreferencesWindowController()
    private var trustTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let img = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "CopyPaste")
            img?.isTemplate = true
            button.image = img
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        store.start()

        HotKeyManager.shared.onPress = { [weak self] in self?.panel.toggle() }
        if !HotKeyManager.shared.register(settings.hotKey) {
            NSLog("CopyPaste: could not register hotkey \(settings.hotKey.display)")
        }

        RightClickTap.shared.onTrigger = { [weak self] in self?.panel.show() }
        RightClickTap.shared.sync()

        if settings.autoPaste && !PasteService.isTrusted { PasteService.requestTrust() }

        // Once Accessibility is granted, enable ⌥+right-click without a restart.
        let t = Timer(timeInterval: 2, repeats: true) { _ in
            MainActor.assumeIsolated { RightClickTap.shared.sync() }
        }
        RunLoop.main.add(t, forMode: .common)
        trustTimer = t
    }

    // MARK: - Menu bar menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let recent = Array((store.items.filter(\.pinned) + store.items.filter { !$0.pinned }).prefix(15))
        if recent.isEmpty {
            let empty = NSMenuItem(title: "Nothing copied yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        for (i, item) in recent.enumerated() {
            var title = item.preview
            if title.count > 55 { title = String(title.prefix(55)) + "…" }
            if item.pinned { title = "📌 " + title }
            let mi = NSMenuItem(title: title, action: #selector(pickItem(_:)), keyEquivalent: i < 9 ? "\(i + 1)" : "")
            mi.target = self
            mi.representedObject = item.id
            if item.kind == .image, let thumb = store.thumbnail(for: item) {
                mi.image = Self.scaled(thumb, maxSide: 32)
            } else {
                let icon = AppIcons.icon(for: item.sourceBundleID).copy() as! NSImage
                icon.size = NSSize(width: 16, height: 16)
                mi.image = icon
            }
            menu.addItem(mi)
        }

        menu.addItem(.separator())
        let open = NSMenuItem(title: "Open Full History   \(settings.hotKey.display)",
                              action: #selector(openPanel), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        let pause = NSMenuItem(title: "Pause Capture", action: #selector(togglePause), keyEquivalent: "")
        pause.target = self
        pause.state = store.paused ? .on : .off
        menu.addItem(pause)

        if !PasteService.isTrusted {
            let warn = NSMenuItem(title: "⚠️ Grant Accessibility Access…",
                                  action: #selector(grantAccess), keyEquivalent: "")
            warn.target = self
            menu.addItem(warn)
        }

        menu.addItem(.separator())
        let prefsItem = NSMenuItem(title: "Settings…", action: #selector(openPrefs), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)
        let quit = NSMenuItem(title: "Quit CopyPaste", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    @objc private func pickItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let item = store.items.first(where: { $0.id == id }) else { return }
        // Let the menu close before pasting into the frontmost app.
        PasteService.paste(item, delay: 0.2)
    }

    @objc private func openPanel() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.panel.show() }
    }

    @objc private func togglePause() { store.paused.toggle() }
    @objc private func grantAccess() { PasteService.requestTrust(); PasteService.openAccessibilitySettings() }
    @objc private func openPrefs() { prefs.show() }

    private static func scaled(_ img: NSImage, maxSide: CGFloat) -> NSImage {
        let s = img.size
        let k = min(maxSide / max(s.width, 1), maxSide / max(s.height, 1), 1)
        let out = img.copy() as! NSImage
        out.size = NSSize(width: s.width * k, height: s.height * k)
        return out
    }
}

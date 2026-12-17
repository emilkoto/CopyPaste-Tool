import AppKit
import SwiftUI

/// Panel that takes keyboard input without activating the app, so the frontmost app
/// is still the one that receives the paste.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published var query = "" { didSet { selected = 0 } }
    @Published var selected = 0
    var lastMouse = NSPoint.zero

    func filtered(_ items: [ClipItem]) -> [ClipItem] {
        let ordered = items.filter(\.pinned) + items.filter { !$0.pinned }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return ordered }
        return ordered.filter { item in
            switch item.kind {
            case .text: return item.text?.localizedStandardContains(q) ?? false
            case .image: return "image picture".localizedStandardContains(q)
            }
        }
    }
}

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private var panel: KeyPanel?
    private let vm = HistoryViewModel()
    private let store = ClipboardStore.shared
    private var keyMonitor: Any?

    var isVisible: Bool { panel?.isVisible ?? false }

    func toggle() { isVisible ? close() : show() }

    func show() {
        let p = panel ?? makePanel()
        panel = p
        vm.query = ""
        vm.selected = 0
        vm.lastMouse = NSEvent.mouseLocation
        p.contentView = NSHostingView(rootView: HistoryView(vm: vm, store: store) { [weak self] item in
            self?.pick(item)
        })
        position(p)
        p.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    func close() {
        if let m = keyMonitor { NSEvent.removeMonitor(m) }
        keyMonitor = nil
        panel?.orderOut(nil)
    }

    private func pick(_ item: ClipItem) {
        close()
        PasteService.paste(item)
    }

    private func makePanel() -> KeyPanel {
        let p = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 460),
                         styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
                         backing: .buffered, defer: true)
        p.isFloatingPanel = true
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = false
        p.delegate = self
        return p
    }

    /// Places the panel next to the pointer, kept inside the screen.
    private func position(_ p: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let vf = screen?.visibleFrame else { return }
        let size = p.frame.size
        let x = min(max(mouse.x, vf.minX + 8), vf.maxX - size.width - 8)
        let y = min(max(mouse.y - size.height, vf.minY + 8), vf.maxY - size.height - 8)
        p.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func installKeyMonitor() {
        if keyMonitor != nil { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self else { return e }
            return MainActor.assumeIsolated { self.handleKey(e) ? nil : e }
        }
    }

    private func handleKey(_ e: NSEvent) -> Bool {
        let items = vm.filtered(store.items)
        let cmd = e.modifierFlags.contains(.command)
        let current = items.indices.contains(vm.selected) ? items[vm.selected] : nil

        switch Int(e.keyCode) {
        case 125: // ↓
            vm.selected = min(vm.selected + 1, max(items.count - 1, 0)); return true
        case 126: // ↑
            vm.selected = max(vm.selected - 1, 0); return true
        case 36, 76: // ↩
            if let current { pick(current) }; return true
        case 53: // esc
            close(); return true
        case 51 where cmd: // ⌘⌫
            if let current {
                store.remove(current)
                vm.selected = min(vm.selected, max(items.count - 2, 0))
            }
            return true
        case 35 where cmd: // ⌘P
            if let current { store.togglePin(current) }; return true
        default:
            if cmd, let c = e.charactersIgnoringModifiers, let n = Int(c), (1...9).contains(n), n <= items.count {
                pick(items[n - 1]); return true
            }
            return false
        }
    }

    func windowDidResignKey(_ notification: Notification) { close() }
}

// MARK: - Views

struct HistoryView: View {
    @ObservedObject var vm: HistoryViewModel
    @ObservedObject var store: ClipboardStore
    var onPick: (ClipItem) -> Void
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = vm.filtered(store.items)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search history", text: $vm.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($searchFocused)
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            Divider()

            if items.isEmpty {
                VStack {
                    Spacer()
                    Text(store.items.isEmpty ? "Nothing copied yet" : "No results")
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                                ClipRow(item: item, index: idx, selected: idx == vm.selected, store: store)
                                    .id(item.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { onPick(item) }
                                    .onHover { inside in
                                        // Only when the mouse really moved (not when the list scrolls via keyboard).
                                        let m = NSEvent.mouseLocation
                                        if inside && m != vm.lastMouse {
                                            vm.lastMouse = m
                                            vm.selected = idx
                                        }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: vm.selected) { _, new in
                        if items.indices.contains(new) { proxy.scrollTo(items[new].id) }
                    }
                }
            }

            Divider()
            HStack(spacing: 12) {
                Hint(key: "↩", label: "paste")
                Hint(key: "⌘1–9", label: "quick")
                Hint(key: "⌘P", label: "pin")
                Hint(key: "⌘⌫", label: "delete")
                Spacer()
                Hint(key: "esc", label: "close")
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
        }
        .frame(width: 440, height: 460)
        .background(VisualEffect())
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
        .onAppear { DispatchQueue.main.async { searchFocused = true } }
    }
}

private struct Hint: View {
    let key: String
    let label: String
    var body: some View {
        HStack(spacing: 3) {
            Text(key).fontWeight(.medium)
            Text(label)
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    }
}

struct ClipRow: View {
    let item: ClipItem
    let index: Int
    let selected: Bool
    let store: ClipboardStore

    private var secondary: Color { selected ? .white.opacity(0.75) : .secondary }

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: AppIcons.icon(for: item.sourceBundleID))
                .resizable().frame(width: 18, height: 18)

            VStack(alignment: .leading, spacing: 2) {
                if item.kind == .image, let img = store.thumbnail(for: item) {
                    Image(nsImage: img)
                        .resizable().aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 160, maxHeight: 54, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                } else {
                    Text(item.preview)
                        .font(.system(size: 13))
                        .lineLimit(2)
                        .truncationMode(.tail)
                }
                Text(subtitle).font(.system(size: 10)).foregroundStyle(secondary)
            }

            Spacer(minLength: 4)
            if item.pinned {
                Image(systemName: "pin.fill").font(.system(size: 10)).foregroundStyle(secondary)
            }
            if index < 9 {
                Text("⌘\(index + 1)").font(.system(size: 11)).foregroundStyle(secondary)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .foregroundStyle(selected ? Color.white : Color.primary)
        .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color.accentColor : Color.clear))
        .help(item.kind == .text ? String((item.text ?? "").prefix(800)) : "Image")
    }

    private var subtitle: String {
        let when = Self.relative.localizedString(for: item.date, relativeTo: Date())
        if let app = item.sourceApp { return "\(app) · \(when)" }
        return when
    }

    static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "en")
        f.unitsStyle = .short
        return f
    }()
}

struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

@MainActor
enum AppIcons {
    private static var cache: [String: NSImage] = [:]
    private static let fallback: NSImage = {
        NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil) ?? NSImage()
    }()

    static func icon(for bundleID: String?) -> NSImage {
        guard let bundleID else { return fallback }
        if let img = cache[bundleID] { return img }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return fallback }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        img.size = NSSize(width: 32, height: 32)
        cache[bundleID] = img
        return img
    }
}

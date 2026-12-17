import AppKit
import Carbon.HIToolbox

struct HotKey: Codable, Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var display: String

    static let `default` = HotKey(
        keyCode: UInt32(kVK_ANSI_V),
        carbonModifiers: UInt32(cmdKey | shiftKey),
        display: "⇧⌘V"
    )

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= UInt32(cmdKey) }
        if flags.contains(.option) { m |= UInt32(optionKey) }
        if flags.contains(.control) { m |= UInt32(controlKey) }
        if flags.contains(.shift) { m |= UInt32(shiftKey) }
        return m
    }

    static func symbols(for flags: NSEvent.ModifierFlags) -> String {
        var s = ""
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option) { s += "⌥" }
        if flags.contains(.shift) { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s
    }

    static func keyName(for event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_DownArrow: return "↓"
        case kVK_UpArrow: return "↑"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return event.charactersIgnoringModifiers?.uppercased() ?? "?"
        }
    }
}

@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()
    private let d = UserDefaults.standard

    @Published var hotKey: HotKey {
        didSet {
            if let data = try? JSONEncoder().encode(hotKey) { d.set(data, forKey: "hotKey") }
            HotKeyManager.shared.register(hotKey)
        }
    }
    @Published var maxItems: Int {
        didSet { d.set(maxItems, forKey: "maxItems"); ClipboardStore.shared.trimAndSave() }
    }
    @Published var autoPaste: Bool {
        didSet { d.set(autoPaste, forKey: "autoPaste") }
    }
    @Published var optionRightClick: Bool {
        didSet { d.set(optionRightClick, forKey: "optionRightClick"); RightClickTap.shared.sync() }
    }

    private init() {
        d.register(defaults: ["maxItems": 200, "autoPaste": true, "optionRightClick": true])
        if let data = d.data(forKey: "hotKey"), let hk = try? JSONDecoder().decode(HotKey.self, from: data) {
            hotKey = hk
        } else {
            hotKey = .default
        }
        maxItems = d.integer(forKey: "maxItems")
        autoPaste = d.bool(forKey: "autoPaste")
        optionRightClick = d.bool(forKey: "optionRightClick")
    }
}

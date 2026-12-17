import AppKit

/// Catches ⌥ Option + right-click in any app and opens the history instead of the context menu.
/// Requires Accessibility access (same as auto-paste).
@MainActor
final class RightClickTap {
    static let shared = RightClickTap()

    var onTrigger: (() -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    fileprivate var swallowNextUp = false

    var isRunning: Bool { tap != nil }

    /// Starts or stops the event tap depending on the preference and the permission.
    func sync() {
        if Settings.shared.optionRightClick && AXIsProcessTrusted() {
            start()
        } else {
            stop()
        }
    }

    private func start() {
        guard tap == nil else { return }
        let mask = (1 << CGEventType.rightMouseDown.rawValue) | (1 << CGEventType.rightMouseUp.rawValue)
        guard let t = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: rightClickCallback,
            userInfo: nil
        ) else { return }
        tap = t
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
    }

    private func stop() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false) }
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        tap = nil
        source = nil
    }

    fileprivate func reenable() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
    }
}

/// The tap is attached to the main run loop, so this callback runs on the main thread.
private func rightClickCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    MainActor.assumeIsolated {
        let me = RightClickTap.shared
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            me.reenable()
            return Unmanaged.passUnretained(event)
        case .rightMouseDown where event.flags.contains(.maskAlternate):
            me.swallowNextUp = true
            DispatchQueue.main.async { me.onTrigger?() }
            return nil
        case .rightMouseUp where me.swallowNextUp:
            me.swallowNextUp = false
            return nil
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}

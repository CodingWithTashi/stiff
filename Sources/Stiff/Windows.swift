import AppKit
import ApplicationServices

/// Finds and raises other apps' windows through the Accessibility API.
enum Windows {
    /// Standard, non-minimized windows of every regular app that isn't hidden.
    static func open() -> [AXUIElement] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isHidden }
            .flatMap { app -> [AXUIElement] in
                let element = AXUIElementCreateApplication(app.processIdentifier)
                AXUIElementSetMessagingTimeout(element, 0.5) // don't hang on a frozen app
                return value(kAXWindowsAttribute, of: element) as? [AXUIElement] ?? []
            }
            .filter {
                value(kAXSubroleAttribute, of: $0) as? String == kAXStandardWindowSubrole
                    && value(kAXMinimizedAttribute, of: $0) as? Bool != true
            }
    }

    static func focused() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.5)
        guard let window = value(kAXFocusedWindowAttribute, of: element),
              CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
        return (window as! AXUIElement)
    }

    static func appName(of window: AXUIElement) -> String {
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        return NSRunningApplication(processIdentifier: pid)?.localizedName ?? "unknown app"
    }

    static func title(of window: AXUIElement) -> String {
        value(kAXTitleAttribute, of: window) as? String ?? ""
    }

    static func raise(_ window: AXUIElement) {
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success else { return }
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        // NSRunningApplication.activate() is ignored when a background app calls it on macOS 14+.
        AXUIElementSetAttributeValue(
            AXUIElementCreateApplication(pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    }

    private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success
        else { return nil }
        return result
    }
}

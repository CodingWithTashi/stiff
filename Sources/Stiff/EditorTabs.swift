import AppKit
import ApplicationServices

/// Moves a code editor to its next open file with the editor's own menu command.
/// No key presses or clicks are simulated.
enum EditorTabs {
    private static let nextFile = [
        "com.microsoft.VSCode": ["Go", "Switch Editor", "Next Editor"],
        "com.apple.dt.Xcode": ["Navigate", "Show Next Tab"],
        "com.google.android.studio": ["Window", "Editor Tabs", "Select Next Tab"],
    ]

    /// Nil if the window doesn't belong to a known editor, otherwise whether the command ran.
    /// The window must be in front; editors disable the command when they aren't.
    static func showNext(in window: AXUIElement) -> Bool? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success,
              let id = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier,
              let path = nextFile[id] else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5) // don't hang on a frozen app
        guard let command = menuItem(path, of: app),
              Windows.value(kAXEnabledAttribute, of: command) as? Bool == true else { return false }
        return AXUIElementPerformAction(command, kAXPressAction as CFString) == .success
    }

    private static func menuItem(_ path: [String], of app: AXUIElement) -> AXUIElement? {
        guard let bar = Windows.value(kAXMenuBarAttribute, of: app),
              CFGetTypeID(bar) == AXUIElementGetTypeID() else { return nil }
        var items = children(of: bar as! AXUIElement)
        var found: AXUIElement?
        for title in path {
            found = items.first { Windows.title(of: $0) == title }
            guard let found else { return nil }
            items = children(of: found).flatMap(children) // an item holds a menu, which holds items
        }
        return found
    }

    private static func children(of element: AXUIElement) -> [AXUIElement] {
        Windows.value(kAXChildrenAttribute, of: element) as? [AXUIElement] ?? []
    }
}

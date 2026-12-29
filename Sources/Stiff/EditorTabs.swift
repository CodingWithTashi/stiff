import AppKit
import ApplicationServices
import StiffCore

/// Runs a code editor's own menu commands: next file, previous file and file search.
/// No key presses or clicks are simulated here.
enum EditorTabs {
    private static let menus: [String: [EditorCommand: [String]]] = [
        "com.microsoft.VSCode": [
            .nextFile: ["Go", "Switch Editor", "Next Editor"],
            .previousFile: ["Go", "Switch Editor", "Previous Editor"],
            .findFile: ["Go", "Go to File…"],
        ],
        "com.apple.dt.Xcode": [
            .nextFile: ["Navigate", "Show Next Tab"],
            .previousFile: ["Navigate", "Show Previous Tab"],
            .findFile: ["File", "Open Quickly…"],
        ],
        "com.google.android.studio": [
            .nextFile: ["Window", "Editor Tabs", "Select Next Tab"],
            .previousFile: ["Window", "Editor Tabs", "Select Previous Tab"],
            .findFile: ["Navigate", "File…"],
        ],
    ]

    /// Whether the window belongs to an editor whose menus are known.
    static func knows(_ window: AXUIElement) -> Bool {
        bundleID(of: window).flatMap { menus[$0] } != nil
    }

    /// Nil if the window doesn't belong to a known editor, otherwise whether the command ran.
    /// The window must be in front; editors disable the command when they aren't.
    static func showNext(in window: AXUIElement) -> Bool? {
        run(.nextFile, in: window)
    }

    /// Nil if the window doesn't belong to a known editor, otherwise whether the command ran.
    static func run(_ command: EditorCommand, in window: AXUIElement) -> Bool? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success,
              let path = bundleID(of: window).flatMap({ menus[$0]?[command] }) else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5) // don't hang on a frozen app
        guard let item = menuItem(path, of: app),
              Windows.value(kAXEnabledAttribute, of: item) as? Bool == true else { return false }
        return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
    }

    private static func bundleID(of window: AXUIElement) -> String? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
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

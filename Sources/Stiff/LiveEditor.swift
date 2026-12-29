import AppKit
import ApplicationServices
import StiffCore

/// The chosen editor windows as playback uses them: menu commands through Accessibility, scrolling
/// with wheel events, and keys sent to the editor's own process. When a key may be sent is decided
/// by playback, not here.
@MainActor
final class LiveEditor: Editor {
    /// Electron editors such as VS Code say what is inside their window only once this is on.
    private static let describesItself = "AXManualAccessibility"

    private let chosen: [AXUIElement]
    private var window: AXUIElement
    private let began = Date()
    /// Mouse movement counts as the person's from here; moving the pointer ourselves pushes it on.
    private var movesCountFrom = Date()
    /// Editors that Stiff asked to describe themselves, to put back afterwards.
    private var asked: [AXUIElement] = []
    /// Its own keyboard state, so a modifier key that is held down never joins a key sent from here.
    private let source = CGEventSource(stateID: .privateState)

    /// `windows` must not be empty.
    init(_ windows: [AXUIElement]) {
        chosen = windows
        window = windows[0]
    }

    var app: String {
        Windows.appName(of: window)
    }

    /// A real key press, click or mouse move since playback began, or a locked screen.
    /// Stiff's own keys and scrolling don't reach these hardware counters.
    var interruption: String? {
        if Engine.isLocked { return "the screen locked" }
        let now = Date()
        func happened(_ event: CGEventType, since start: Date) -> Bool {
            CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: event) < now.timeIntervalSince(start)
        }
        let used = happened(.keyDown, since: began) || happened(.leftMouseDown, since: began)
            || happened(.rightMouseDown, since: began) || happened(.mouseMoved, since: movesCountFrom)
        return used ? "the keyboard or mouse was used" : nil
    }

    var inFront: Bool {
        Windows.focused() == window
    }

    func bringForward() async -> Bool {
        if inFront { return true }
        if await show(window) { return true }
        return await showNextWindow()
    }

    func showNextWindow() async -> Bool {
        // Each other chosen window gets one try, in order.
        var tried = window
        for _ in chosen.dropFirst() {
            guard let next = nextWindow(after: tried, chosen: chosen, open: Windows.open()),
                  next != window else { return false }
            if await show(next) {
                window = next
                return true
            }
            tried = next
        }
        return false
    }

    func run(_ command: EditorCommand) -> Bool {
        EditorTabs.run(command, in: window) == true
    }

    func scroll(_ direction: Int) {
        guard let frame, let pointer = CGEvent(source: nil)?.location else { return }
        // The wheel turns whatever is under the pointer, so the pointer goes to the middle of the window.
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        if abs(pointer.x - middle.x) > 1 || abs(pointer.y - middle.y) > 1 {
            CGWarpMouseCursorPosition(middle)
            movesCountFrom = Date().addingTimeInterval(0.3)
        }
        // A positive wheel value scrolls up.
        let wheel = CGEvent(scrollWheelEvent2Source: source, units: .line, wheelCount: 1,
                            wheel1: Int32(-direction), wheel2: 0, wheel3: 0)
        wheel?.flags = []
        wheel?.post(tap: .cghidEventTap)
    }

    /// Nil unless the editor is the app in front.
    func focused() -> AXUIElement? {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5) // don't hang on a frozen app
        if Windows.value(Self.describesItself, of: app) as? Bool == false,
           AXUIElementSetAttributeValue(app, Self.describesItself as CFString, kCFBooleanTrue) == .success {
            asked.append(app)
        }
        guard let element = Windows.value(kAXFocusedUIElementAttribute, of: app),
              CFGetTypeID(element) == AXUIElementGetTypeID() else { return nil }
        return (element as! AXUIElement)
    }

    /// A text field or the text part of a combo box. A code editor is a text area, which is neither.
    func isOneLineBox(_ element: AXUIElement) -> Bool {
        let role = Windows.value(kAXRoleAttribute, of: element) as? String
        return role == kAXTextFieldRole || role == kAXComboBoxRole
    }

    func text(of element: AXUIElement) -> String? {
        Windows.value(kAXValueAttribute, of: element) as? String
    }

    func type(_ character: Character) {
        send(key: 0, text: String(character))
    }

    func press(_ key: Key) {
        switch key {
        // An arrow key carries these two marks on a real keyboard too. Neither is a modifier key.
        case .down: send(key: 125, flags: [.maskNumericPad, .maskSecondaryFn])
        case .return: send(key: 36)
        case .escape: send(key: 53)
        }
    }

    func wait(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds), tolerance: .milliseconds(10))
    }

    /// Puts back what playback switched on in the editors.
    func finish() {
        for app in asked {
            AXUIElementSetAttributeValue(app, Self.describesItself as CFString, kCFBooleanFalse)
        }
        asked = []
    }

    private var pid: pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        return pid
    }

    private var frame: CGRect? {
        guard let position = Windows.value(kAXPositionAttribute, of: window),
              let size = Windows.value(kAXSizeAttribute, of: window),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var frame = CGRect.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin)
        AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        return frame
    }

    private func show(_ window: AXUIElement) async -> Bool {
        Windows.raise(window)
        await wait(0.5)
        return Windows.focused() == window
    }

    /// Sends a key press and release to the editor's process only, with no modifier keys.
    /// With `text`, the key carries that text instead of its own letter.
    private func send(key: CGKeyCode, text: String? = nil, flags: CGEventFlags = []) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            event.flags = flags
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.postToPid(pid)
        }
    }
}

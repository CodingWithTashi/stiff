import Foundation

/// A menu command that every supported editor has.
public enum EditorCommand: String, Sendable {
    case nextFile, previousFile, findFile
}

/// A key playback may press, and only while the file search box has the keyboard.
public enum Key: String, Sendable {
    case down, `return`, escape
}

/// The editor on screen, as playback needs it. Stiff's own is built on Accessibility; the tests
/// use a pretend one.
@MainActor
public protocol Editor {
    /// Something that can have the keyboard, such as a text box.
    associatedtype Element: Equatable

    /// The app playback is in, for the trace.
    var app: String { get }
    /// Why playback has to stop now, such as the person using the keyboard or mouse. Nil to go on.
    var interruption: String? { get }
    /// Whether the window playback is in is the one in front.
    var inFront: Bool { get }
    /// Puts a chosen editor window in front if none is. False if none comes forward.
    func bringForward() async -> Bool
    /// Moves to the next chosen editor window. False if there is no other.
    func showNextWindow() async -> Bool
    /// Runs one of the editor's own menu commands. False if it is missing or switched off.
    func run(_ command: EditorCommand) -> Bool
    /// Turns the scroll wheel one notch over the window: 1 is down, -1 is up.
    func scroll(_ direction: Int)
    /// What has the keyboard, if that can be told.
    func focused() -> Element?
    /// Whether `element` is a one-line text box. The code editor is not.
    func isOneLineBox(_ element: Element) -> Bool
    func text(of element: Element) -> String?
    func type(_ character: Character)
    func press(_ key: Key)
    func wait(_ seconds: Double) async
}

/// Plays `script` once and says why it ended. A step that fails is recorded and the next one still
/// plays; playback ends early only when the person takes over or no editor window can be shown.
@MainActor
public func play<E: Editor>(
    _ script: Script, in editor: E, trace: Trace, status: (String) -> Void = { _ in }
) async -> String {
    let player = Player(editor: editor, trace: trace)
    var notDone = 0
    for (index, step) in script.steps.enumerated() {
        guard player.going else { break }
        player.number = index + 1
        guard await editor.bringForward() else {
            player.note("result", "no editor window could be shown", ok: false)
            return "no editor window could be shown"
        }
        status("step \(player.number) of \(script.steps.count), \(step)")
        player.note("step", "\(step)")
        let problem = await player.perform(step)
        guard player.going else { break }
        player.note("result", problem ?? "done", ok: problem == nil)
        if problem != nil { notDone += 1 }
        if player.number < script.steps.count { _ = await player.rest(script.gap) }
    }
    if Task.isCancelled { return "switched off" }
    if let interruption = editor.interruption { return interruption }
    return notDone == 0 ? "finished" : "finished, \(notDone) step\(notDone == 1 ? "" : "s") couldn't be done"
}

@MainActor
private final class Player<E: Editor> {
    private let editor: E
    private let trace: Trace
    /// The step being played, counted from 1.
    var number = 0

    init(editor: E, trace: Trace) {
        self.editor = editor
        self.trace = trace
    }

    /// False once playback has to stop: it was switched off or the person took over.
    var going: Bool {
        !Task.isCancelled && editor.interruption == nil
    }

    func note(_ action: String, _ detail: String, ok: Bool = true) {
        trace.record(step: number, action, detail, in: editor.app, ok: ok)
    }

    /// Waits in short slices, so that taking over is noticed within a moment. False if playback has to stop.
    func rest(_ seconds: Double) async -> Bool {
        var left = seconds
        while left > 0, going {
            let slice = min(left, 0.25)
            await editor.wait(slice)
            left -= slice
        }
        return going
    }

    /// Plays one step. Returns what went wrong, or nil.
    func perform(_ step: Step) async -> String? {
        switch step {
        case .pause(let seconds):
            _ = await rest(seconds)
            return nil
        case .nextTab:
            return command(.nextFile) ? nil : "there is no next tab"
        case .previousTab:
            return command(.previousFile) ? nil : "there is no previous tab"
        case .nextWindow:
            let moved = await editor.showNextWindow()
            note("window", "next", ok: moved)
            return moved ? nil : "no other editor window is open"
        case .scroll(let ticks, let perSecond):
            for _ in 0..<abs(ticks) {
                guard going else { return nil }
                guard editor.inFront else { return "the window went behind another" }
                editor.scroll(ticks.signum())
                note("scroll", ticks > 0 ? "down" : "up")
                guard await rest(1 / Double(perSecond)) else { return nil }
            }
            return nil
        case .openFile(let name, let result):
            return await open(name, match: result)
        }
    }

    /// Opens a file through the editor's file search. Keys go only to a one-line box that took the
    /// keyboard after the editor's own file search command, and only while it still has it. In any
    /// other case the step ends without another key, so nothing can be typed into the code.
    private func open(_ name: String, match: Int) async -> String? {
        guard let before = await focus(where: { _ in true }) else { return "can't tell what has the keyboard" }
        guard command(.findFile) else { return "file search isn't available" }
        guard let box = await focus(where: { $0 != before && self.editor.isOneLineBox($0) }) else {
            return going ? "the search box didn't open" : nil
        }
        for character in name {
            guard going else { return nil }
            guard editor.focused() == box else { return "the search box lost the keyboard" }
            editor.type(character)
            note("key", String(character))
            guard await rest(0.1) else { return nil }
        }
        // Gives the editor a moment to list its matches.
        guard await rest(1) else { return nil }
        if let text = editor.text(of: box), text != name {
            return close(box, "the search box didn't take the name")
        }
        for _ in 1..<match {
            guard press(.down, in: box) else { return "the search box lost the keyboard" }
            guard await rest(0.2) else { return nil }
        }
        guard press(.return, in: box) else { return "the search box lost the keyboard" }
        // The box goes away once a file opens.
        for _ in 0..<20 {
            if editor.focused() != box { return nil }
            guard await rest(0.1) else { return nil }
        }
        return close(box, "no file matched")
    }

    private func command(_ command: EditorCommand) -> Bool {
        let worked = editor.run(command)
        note("menu", command.rawValue, ok: worked)
        return worked
    }

    /// What has the keyboard, once it passes `test`. Looks for up to 2 seconds, as editors take a moment.
    private func focus(where test: (E.Element) -> Bool) async -> E.Element? {
        for _ in 0..<20 {
            if let element = editor.focused(), test(element) { return element }
            guard await rest(0.1) else { return nil }
        }
        return nil
    }

    /// Presses a key if the search box still has the keyboard. False if it doesn't.
    private func press(_ key: Key, in box: E.Element) -> Bool {
        guard editor.focused() == box else { return false }
        editor.press(key)
        note("key", key.rawValue)
        return true
    }

    /// Closes the search box, if it still has the keyboard, and passes on what went wrong.
    private func close(_ box: E.Element, _ problem: String) -> String {
        _ = press(.escape, in: box)
        return problem
    }
}

import Foundation
import Testing
@testable import StiffCore

/// A pretend editor that notes what playback does to it.
@MainActor
private final class FakeEditor: Editor {
    /// What playback did, in order.
    var did: [String] = []
    var waited = 0.0

    var app = "Code"
    var interruption: String?
    var inFront = true
    var comesForward = true
    var hasAnotherWindow = true
    var commands: Set<EditorCommand> = [.nextFile, .previousFile, .findFile]

    /// What has the keyboard: 1 is the code editor, 2 the file search box, 3 some other one-line box.
    var keyboard: Int? = 1
    var searchOpens = true
    var boxKeepsText = true
    var fileMatches = true
    var boxText = ""
    /// Keys that reached anything but the search box. Must stay empty.
    var strayKeys = ""
    /// Runs on every wait, so a test can change the editor part-way through.
    var whileWaiting: (FakeEditor) -> Void = { _ in }

    func bringForward() async -> Bool { comesForward }

    func showNextWindow() async -> Bool {
        did.append("next window")
        return hasAnotherWindow
    }

    func run(_ command: EditorCommand) -> Bool {
        guard commands.contains(command) else { return false }
        did.append("menu \(command)")
        if command == .findFile, searchOpens { keyboard = 2 }
        return true
    }

    func scroll(_ direction: Int) { did.append("scroll \(direction)") }
    func focused() -> Int? { keyboard }
    func isOneLineBox(_ element: Int) -> Bool { element != 1 }
    func text(of element: Int) -> String? { element == 2 ? boxText : nil }

    func type(_ character: Character) {
        did.append("type \(character)")
        if keyboard != 2 { strayKeys.append(character) } else if boxKeepsText { boxText.append(character) }
    }

    func press(_ key: Key) {
        did.append("key \(key)")
        if keyboard != 2 {
            strayKeys += "<\(key)>"
        } else if key == .escape || (key == .return && fileMatches) {
            keyboard = 1
        }
    }

    func wait(_ seconds: Double) async {
        waited += seconds
        whileWaiting(self)
    }
}

private struct Played {
    let reason: String
    let trace: [TraceLine]

    /// How each step ended.
    var results: [String] {
        trace.filter { $0.action == "result" }.map { ($0.ok == true ? "" : "failed: ") + ($0.detail ?? "") }
    }
}

@MainActor
private func run(_ steps: [Step], gap: Double = 0, in editor: FakeEditor) async -> Played {
    let url = temporaryTrace()
    let reason = await play(Script(gap: gap, steps: steps), in: editor, trace: Trace(url: url))
    return Played(reason: reason, trace: (try? traceLines(in: url)) ?? [])
}

private let openEngine = Step.openFile(name: "Engine.swift", result: 1)
private let tookOver = "the keyboard or mouse was used"

@Test @MainActor func aScriptPlaysItsStepsInOrder() async {
    let editor = FakeEditor()
    let played = await run([.nextTab, .scroll(ticks: 2, perSecond: 10), .previousTab, .nextWindow], in: editor)
    #expect(editor.did == ["menu nextFile", "scroll 1", "scroll 1", "menu previousFile", "next window"])
    #expect(played.reason == "finished")
    #expect(played.results == ["done", "done", "done", "done"])
}

@Test @MainActor func negativeTicksTurnTheWheelUp() async {
    let editor = FakeEditor()
    _ = await run([.scroll(ticks: -3, perSecond: 10)], in: editor)
    #expect(editor.did == ["scroll -1", "scroll -1", "scroll -1"])
}

@Test @MainActor func aFileIsOpenedByTypingItsNameInTheSearchBox() async {
    let editor = FakeEditor()
    let played = await run([openEngine], in: editor)
    #expect(editor.boxText == "Engine.swift")
    #expect(editor.did.first == "menu findFile")
    #expect(editor.did.last == "key return")
    #expect(editor.strayKeys == "")
    #expect(played.results == ["done"])
}

@Test @MainActor func aLaterMatchIsReachedWithTheDownArrow() async {
    let editor = FakeEditor()
    _ = await run([.openFile(name: "a.md", result: 3)], in: editor)
    #expect(editor.did.suffix(3) == ["key down", "key down", "key return"])
}

@Test @MainActor func nothingIsTypedWhenTheSearchBoxDoesNotOpen() async {
    let editor = FakeEditor()
    editor.searchOpens = false
    let played = await run([openEngine], in: editor)
    #expect(editor.did == ["menu findFile"])
    #expect(played.results == ["failed: the search box didn't open"])
}

/// Such as a rename box: a one-line box, but not one that file search opened.
@Test @MainActor func nothingIsTypedIntoABoxThatAlreadyHadTheKeyboard() async {
    let editor = FakeEditor()
    editor.keyboard = 3
    editor.searchOpens = false
    let played = await run([openEngine], in: editor)
    #expect(editor.did == ["menu findFile"])
    #expect(played.results == ["failed: the search box didn't open"])
}

@Test @MainActor func nothingIsTypedWhenFileSearchIsNotOnTheMenu() async {
    let editor = FakeEditor()
    editor.commands = []
    let played = await run([openEngine], in: editor)
    #expect(editor.did == [])
    #expect(played.results == ["failed: file search isn't available"])
}

@Test @MainActor func nothingIsTypedWhenItIsUnclearWhatHasTheKeyboard() async {
    let editor = FakeEditor()
    editor.keyboard = nil
    let played = await run([openEngine], in: editor)
    #expect(editor.did == [])
    #expect(played.results == ["failed: can't tell what has the keyboard"])
}

@Test @MainActor func typingStopsTheMomentTheSearchBoxLosesTheKeyboard() async {
    let editor = FakeEditor()
    editor.whileWaiting = { if $0.boxText == "Eng" { $0.keyboard = 1 } }
    let played = await run([openEngine], in: editor)
    #expect(editor.boxText == "Eng")
    #expect(editor.strayKeys == "")
    #expect(!editor.did.contains { $0.hasPrefix("key") })
    #expect(played.results == ["failed: the search box lost the keyboard"])
}

@Test @MainActor func aBoxThatDidNotTakeTheNameIsClosedWithoutOpeningAnything() async {
    let editor = FakeEditor()
    editor.boxKeepsText = false
    let played = await run([openEngine], in: editor)
    #expect(editor.did.last == "key escape")
    #expect(!editor.did.contains("key return"))
    #expect(played.results == ["failed: the search box didn't take the name"])
}

@Test @MainActor func aSearchWithNoMatchIsClosedAndTheScriptGoesOn() async {
    let editor = FakeEditor()
    editor.fileMatches = false
    let played = await run([openEngine, .nextTab], in: editor)
    #expect(editor.did.suffix(3) == ["key return", "key escape", "menu nextFile"])
    #expect(editor.strayKeys == "")
    #expect(played.results == ["failed: no file matched", "done"])
}

@Test @MainActor func aMissingTabIsRecordedAndTheScriptGoesOn() async {
    let editor = FakeEditor()
    editor.commands = [.previousFile]
    let played = await run([.nextTab, .previousTab], in: editor)
    #expect(editor.did == ["menu previousFile"])
    #expect(played.results == ["failed: there is no next tab", "done"])
}

@Test @MainActor func aMissingWindowIsRecordedAndTheScriptGoesOn() async {
    let editor = FakeEditor()
    editor.hasAnotherWindow = false
    let played = await run([.nextWindow, .nextTab], in: editor)
    #expect(played.results == ["failed: no other editor window is open", "done"])
}

/// The panel shows this line, so a script whose steps didn't work isn't mistaken for one that did.
@Test @MainActor func theEndSaysHowManyStepsCouldNotBeDone() async {
    let editor = FakeEditor()
    editor.commands = []
    #expect(await run([.nextTab, .pause(seconds: 1), .previousTab], in: editor).reason == "finished, 2 steps couldn't be done")
    #expect(await run([.nextTab, .pause(seconds: 1)], in: editor).reason == "finished, 1 step couldn't be done")
    #expect(await run([.pause(seconds: 1)], in: editor).reason == "finished")
}

@Test @MainActor func playbackStopsWhenThePersonTakesOver() async {
    let editor = FakeEditor()
    editor.whileWaiting = { if $0.did.count == 2 { $0.interruption = tookOver } }
    let played = await run([.scroll(ticks: 10, perSecond: 10), .nextTab], in: editor)
    #expect(editor.did == ["scroll 1", "scroll 1"])
    #expect(played.reason == tookOver)
}

@Test @MainActor func noMoreKeysAreSentOnceThePersonTakesOver() async {
    let editor = FakeEditor()
    editor.whileWaiting = { if $0.boxText == "En" { $0.interruption = tookOver } }
    let played = await run([openEngine], in: editor)
    #expect(editor.boxText == "En")
    #expect(!editor.did.contains { $0.hasPrefix("key") })
    #expect(played.reason == tookOver)
}

@Test @MainActor func playbackEndsWhenNoEditorWindowCanBeShown() async {
    let editor = FakeEditor()
    editor.comesForward = false
    let played = await run([.nextTab, .nextTab], in: editor)
    #expect(editor.did == [])
    #expect(played.reason == "no editor window could be shown")
}

@Test @MainActor func scrollingStopsWhenTheWindowGoesBehindAnother() async {
    let editor = FakeEditor()
    editor.whileWaiting = { if $0.did.count == 3 { $0.inFront = false } }
    let played = await run([.scroll(ticks: 10, perSecond: 10)], in: editor)
    #expect(editor.did.count == 3)
    #expect(played.results == ["failed: the window went behind another"])
}

/// 10 ticks at 5 a second, a 3 second pause, and a 2 second gap after each step but the last.
@Test @MainActor func stepsKeepTheirPace() async {
    let editor = FakeEditor()
    _ = await run([.scroll(ticks: 10, perSecond: 5), .pause(seconds: 3), .nextTab], gap: 2, in: editor)
    #expect(abs(editor.waited - (2 + 3 + 2 * 2)) < 0.001)
}

@Test @MainActor func theStatusNamesTheStepBeingPlayed() async {
    var said: [String] = []
    let script = Script(gap: 0, steps: [.nextTab, .scroll(ticks: 5, perSecond: 10)])
    _ = await play(script, in: FakeEditor(), trace: Trace(url: temporaryTrace())) { said.append($0) }
    #expect(said == ["step 1 of 2, next tab", "step 2 of 2, scroll down 5"])
}

@Test @MainActor func everyActionGoesInTheTrace() async {
    let played = await run([.nextTab, .openFile(name: "a.md", result: 2)], in: FakeEditor())
    #expect(played.trace.map { "\($0.step ?? 0) \($0.action) \($0.detail ?? "")" } == [
        "1 step next tab", "1 menu nextFile", "1 result done",
        "2 step open a.md, match 2", "2 menu findFile", "2 key a", "2 key .", "2 key m", "2 key d",
        "2 key down", "2 key return", "2 result done",
    ])
    #expect(played.trace.allSatisfy { $0.app == "Code" })
}

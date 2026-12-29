import Foundation
import Testing
@testable import StiffCore

private func script(_ json: String) throws -> Script {
    try Script(json: Data(json.utf8))
}

/// What a script is turned down with, or nil if it is accepted.
private func problem(_ json: String) -> String? {
    do {
        _ = try script(json)
        return nil
    } catch {
        return "\(error)"
    }
}

@Test func readsEveryKindOfStep() throws {
    let read = try script("""
        {"gap": 2, "steps": [
            {"do": "scroll", "ticks": 30, "perSecond": 20},
            {"do": "pause", "seconds": 1.5},
            {"do": "nextTab"},
            {"do": "previousTab"},
            {"do": "openFile", "name": "Engine.swift", "result": 2},
            {"do": "nextWindow"}
        ]}
        """)
    #expect(read == Script(gap: 2, steps: [
        .scroll(ticks: 30, perSecond: 20), .pause(seconds: 1.5), .nextTab, .previousTab,
        .openFile(name: "Engine.swift", result: 2), .nextWindow,
    ]))
}

@Test func settingsLeftOutGetTheirDefaults() throws {
    let read = try script(#"{"steps": [{"do": "scroll", "ticks": -5}, {"do": "openFile", "name": "README.md"}]}"#)
    #expect(read == Script(gap: 1, steps: [
        .scroll(ticks: -5, perSecond: 10), .openFile(name: "README.md", result: 1),
    ]))
}

@Test func thereIsNoStepThatTypesIntoTheEditor() {
    #expect(problem(#"{"steps": [{"do": "nextTab"}, {"do": "type", "text": "hello"}]}"#)
        == #"Step 2: there is no "type" step."#)
}

@Test func aScriptNeedsStepsButNotTooMany() {
    #expect(problem(#"{"steps": []}"#) == "A script needs 1 to 200 steps.")
    let many = Array(repeating: #"{"do": "nextTab"}"#, count: 201).joined(separator: ",")
    #expect(problem("{\"steps\": [\(many)]}") == "A script needs 1 to 200 steps.")
}

@Test func somethingThatIsNotAScriptIsTurnedDown() {
    #expect(problem("hello") == #"A script looks like {"steps": [{"do": "nextTab"}]}."#)
    #expect(problem(#"{"steps": [{"do": "scroll", "ticks": "many"}]}"#)
        == #"A script looks like {"steps": [{"do": "nextTab"}]}. Check steps, step 1, ticks."#)
}

@Test(arguments: [
    (#"{"do": "scroll"}"#, "Step 1: scroll needs ticks from -500 to 500, and not 0."),
    (#"{"do": "scroll", "ticks": 0}"#, "Step 1: scroll needs ticks from -500 to 500, and not 0."),
    (#"{"do": "scroll", "ticks": 501}"#, "Step 1: scroll needs ticks from -500 to 500, and not 0."),
    (#"{"do": "scroll", "ticks": 5, "perSecond": 0}"#, "Step 1: perSecond must be from 1 to 60."),
    (#"{"do": "scroll", "ticks": 5, "perSecond": 61}"#, "Step 1: perSecond must be from 1 to 60."),
    (#"{"do": "pause"}"#, "Step 1: pause needs seconds, above 0 and at most 60."),
    (#"{"do": "pause", "seconds": 0}"#, "Step 1: pause needs seconds, above 0 and at most 60."),
    (#"{"do": "pause", "seconds": 61}"#, "Step 1: pause needs seconds, above 0 and at most 60."),
    (#"{"do": "openFile"}"#, "Step 1: openFile needs a file name made of letters, digits and . _ - /"),
    (#"{"do": "openFile", "name": ">Reload Window"}"#, "Step 1: openFile needs a file name made of letters, digits and . _ - /"),
    (#"{"do": "openFile", "name": "a.txt", "result": 0}"#, "Step 1: result must be from 1 to 20."),
    (#"{"do": "openFile", "name": "a.txt", "result": 21}"#, "Step 1: result must be from 1 to 20."),
])
func aStepOutsideItsLimitsIsTurnedDown(step: String, message: String) {
    #expect(problem("{\"steps\": [\(step)]}") == message)
}

@Test func theGapBetweenStepsHasLimits() {
    #expect(problem(#"{"gap": -1, "steps": [{"do": "nextTab"}]}"#) == "gap must be from 0 to 60 seconds.")
    #expect(problem(#"{"gap": 61, "steps": [{"do": "nextTab"}]}"#) == "gap must be from 0 to 60 seconds.")
    #expect(problem(#"{"gap": 0, "steps": [{"do": "nextTab"}]}"#) == nil)
}

@Test(arguments: [
    "Engine.swift", "Sources/Stiff/Engine.swift", ".gitignore", "_layout.tsx", "build-info_2.gradle.kts", "Übersicht.md",
])
func anOrdinaryFileNameCanBeSearchedFor(name: String) {
    #expect(isFileName(name))
}

/// Editors give some characters in their search box another meaning: ">" runs a command in
/// VS Code, "task " runs a task, "/" opens settings in Android Studio.
@Test(arguments: [
    "", ">Reload Window", "task build", "debug app", "a b", "@symbol", "#symbol", ":12", "a.swift:12",
    "/plugins", "-flag", "a\nb", "?", "%text", "a\tb", String(repeating: "a", count: 101),
])
func aNameThatCouldDoMoreThanFindAFileIsTurnedDown(name: String) {
    #expect(!isFileName(name))
}

@Test func aStepReadsAsPlainWords() {
    #expect("\(Step.scroll(ticks: 30, perSecond: 10))" == "scroll down 30")
    #expect("\(Step.scroll(ticks: -4, perSecond: 10))" == "scroll up 4")
    #expect("\(Step.pause(seconds: 1.5))" == "pause 1.5 s")
    #expect("\(Step.pause(seconds: 3))" == "pause 3 s")
    #expect("\(Step.nextTab)" == "next tab")
    #expect("\(Step.previousTab)" == "previous tab")
    #expect("\(Step.openFile(name: "Engine.swift", result: 1))" == "open Engine.swift")
    #expect("\(Step.openFile(name: "Engine.swift", result: 2))" == "open Engine.swift, match 2")
    #expect("\(Step.nextWindow)" == "next window")
}

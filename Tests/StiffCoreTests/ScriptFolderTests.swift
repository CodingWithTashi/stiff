import Foundation
import Testing
@testable import StiffCore

private func temporaryFolder() -> ScriptFolder {
    ScriptFolder(url: FileManager.default.temporaryDirectory.appending(path: "stiff-\(UUID().uuidString)/Scripts"))
}

private func put(_ name: String, _ text: String = #"{"steps": [{"do": "nextTab"}]}"#, in folder: ScriptFolder) throws {
    try FileManager.default.createDirectory(at: folder.url, withIntermediateDirectories: true)
    try Data(text.utf8).write(to: folder.url.appending(path: name))
}

@Test func theFirstVisitMakesTheFolderWithASampleThatPlays() throws {
    let folder = temporaryFolder()
    folder.prepare()
    #expect(folder.names() == ["sample.json"])
    #expect(try !folder.script(named: "sample.json").steps.isEmpty)
}

@Test func aFolderThatIsAlreadyThereIsLeftAsItIs() throws {
    let folder = temporaryFolder()
    try put("mine.json", in: folder)
    folder.prepare()
    #expect(folder.names() == ["mine.json"])
}

@Test func onlyScriptsAreListedAndInOrder() throws {
    let folder = temporaryFolder()
    try put("review.json", in: folder)
    try put("browse.json", in: folder)
    try put("notes.txt", in: folder)
    #expect(folder.names() == ["browse.json", "review.json"])
}

@Test func aFolderThatIsNotThereHasNoScripts() {
    #expect(temporaryFolder().names() == [])
}

@Test func aScriptIsReadByName() throws {
    let folder = temporaryFolder()
    try put("browse.json", #"{"gap": 0, "steps": [{"do": "previousTab"}]}"#, in: folder)
    #expect(try folder.script(named: "browse.json") == Script(gap: 0, steps: [.previousTab]))
}

@Test func aScriptThatCannotBeReadSaysSo() throws {
    let folder = temporaryFolder()
    try put("broken.json", "{", in: folder)
    #expect(throws: ScriptError(description: "Can't read gone.json.")) { try folder.script(named: "gone.json") }
    #expect(throws: ScriptError(description: #"A script looks like {"steps": [{"do": "nextTab"}]}."#)) {
        try folder.script(named: "broken.json")
    }
}

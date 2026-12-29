import Foundation
import Testing
@testable import StiffCore

private func temporaryLog() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "stiff-\(UUID().uuidString)/Stiff.log")
}

/// Log lines without their timestamps.
private func messages(in url: URL) throws -> [String] {
    try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { String($0.dropFirst(21)) }
}

@Test func logRecordsEachSwitchAndTheTotal() throws {
    let url = temporaryLog()
    let log = RunLog(url: url)
    log.started(for: 3 * 3600 + 42 * 60)
    log.switched(to: "Finder")
    log.switched(to: "Slack")
    log.ended("time is up")
    #expect(try messages(in: url) == [
        "START 3h 42m",
        "switch 1 -> Finder",
        "switch 2 -> Slack",
        "END time is up, switches: 2",
    ])
}

@Test func failedSwitchIsLoggedButNotCounted() throws {
    let url = temporaryLog()
    let log = RunLog(url: url)
    log.started(for: 300)
    log.failed(to: "Xcode")
    log.switched(to: "Finder")
    log.ended("switched off")
    #expect(try messages(in: url) == [
        "START 0h 5m",
        "failed -> Xcode",
        "switch 1 -> Finder",
        "END switched off, switches: 1",
    ])
}

@Test func aNewRunKeepsEarlierRunsInTheLog() throws {
    let url = temporaryLog()
    for _ in 0..<2 {
        let log = RunLog(url: url)
        log.started(for: 60)
        log.ended("time is up")
    }
    #expect(try messages(in: url).count == 4)
}

@Test func aWaitIsLoggedOnceUntilTheNextSwitch() throws {
    let url = temporaryLog()
    let log = RunLog(url: url)
    log.waiting("typing")
    log.waiting("typing")
    log.waiting("screen locked")
    log.switched(to: "Finder")
    log.waiting("typing")
    #expect(try messages(in: url) == [
        "waiting: typing",
        "waiting: screen locked",
        "switch 1 -> Finder",
        "waiting: typing",
    ])
}

@Test func logSaysWhetherTheEditorMovedToItsNextFile() throws {
    let url = temporaryLog()
    let log = RunLog(url: url)
    log.switched(to: "Code")
    log.nextFile(in: "Code", worked: true)
    log.switched(to: "Xcode")
    log.nextFile(in: "Xcode", worked: false)
    #expect(try messages(in: url) == [
        "switch 1 -> Code",
        "next file in Code",
        "switch 2 -> Xcode",
        "no next file in Xcode",
    ])
}

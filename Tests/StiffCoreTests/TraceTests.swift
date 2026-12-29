import Foundation
import Testing
@testable import StiffCore

/// One line of a trace file.
struct TraceLine: Decodable, Equatable {
    var t: Double
    var step: Int?
    var action: String
    var detail: String?
    var app: String?
    var ok: Bool?
    var at: String?
}

func temporaryTrace() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "stiff-\(UUID().uuidString)/trace.jsonl")
}

func traceLines(in url: URL) throws -> [TraceLine] {
    try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map {
        try JSONDecoder().decode(TraceLine.self, from: Data($0.utf8))
    }
}

/// A clock the test moves by hand.
private final class Clock {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
}

@Test func aTraceTimesEachActionFromTheStart() throws {
    let url = temporaryTrace(), clock = Clock()
    let trace = Trace(url: url) { clock.now }
    trace.started(script: "sample.json")
    clock.now += 1.5
    trace.record(step: 1, "scroll", "down", in: "Code")
    clock.now += 0.25
    trace.record(step: 2, "key", "E", in: "Xcode")
    clock.now += 2
    trace.ended("finished")
    #expect(try traceLines(in: url) == [
        TraceLine(t: 0, action: "start", detail: "sample.json", at: "2027-01-15T08:00:00Z"),
        TraceLine(t: 1.5, step: 1, action: "scroll", detail: "down", app: "Code", ok: true),
        TraceLine(t: 1.75, step: 2, action: "key", detail: "E", app: "Xcode", ok: true),
        TraceLine(t: 3.75, action: "end", detail: "finished"),
    ])
}

@Test func anActionThatDidNotWorkIsMarked() throws {
    let url = temporaryTrace()
    let trace = Trace(url: url)
    trace.started(script: "sample.json")
    trace.record(step: 3, "result", "no file matched", in: "Code", ok: false)
    let line = try #require(try traceLines(in: url).last)
    #expect(line.ok == false)
    #expect(line.detail == "no file matched")
}

@Test func nothingIsAddedAfterTheEnd() throws {
    let url = temporaryTrace()
    let trace = Trace(url: url)
    trace.started(script: "sample.json")
    trace.ended("switched off")
    trace.record(step: 1, "scroll", "down", in: "Code")
    trace.ended("finished")
    #expect(try traceLines(in: url).map(\.action) == ["start", "end"])
}

@Test func aPathInATraceIsWrittenPlainly() throws {
    let url = temporaryTrace()
    let trace = Trace(url: url)
    trace.record(step: 1, "step", "open Sources/Stiff/Engine.swift", in: "Code")
    #expect(try String(contentsOf: url, encoding: .utf8).contains("open Sources/Stiff/Engine.swift"))
}

@Test func eachPlaybackGetsItsOwnFile() {
    let folder = URL(filePath: "/tmp/traces"), start = Date(timeIntervalSince1970: 1_800_000_000)
    let first = Trace.newURL(in: folder, at: start), second = Trace.newURL(in: folder, at: start + 1)
    #expect(first != second)
    #expect(first.deletingLastPathComponent().path == folder.path)
    #expect(first.lastPathComponent.hasPrefix("playback-"))
    #expect(first.pathExtension == "jsonl")
}

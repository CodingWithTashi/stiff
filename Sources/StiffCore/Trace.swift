import Foundation

/// A record of one playback: one JSON object per line, each with the seconds since the start,
/// so two runs of the same script can be compared line by line.
public final class Trace {
    public static let folder = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Logs/Stiff")

    /// A new file for a playback that starts at `start`, named by that time.
    public static func newURL(in folder: URL = Trace.folder, at start: Date = Date()) -> URL {
        let name = DateFormatter()
        name.locale = Locale(identifier: "en_US_POSIX")
        name.dateFormat = "yyyy-MM-dd-HHmmss"
        return folder.appending(path: "playback-\(name.string(from: start)).jsonl")
    }

    private struct Line: Encodable {
        var t: Double
        var step: Int?
        var action: String
        var detail: String
        var app: String?
        var ok: Bool?
        var at: String?
    }

    private let url: URL
    private let now: () -> Date
    private var start: Date?
    private var over = false

    public init(url: URL, now: @escaping () -> Date = Date.init) {
        self.url = url
        self.now = now
    }

    public func started(script: String) {
        let start = now()
        self.start = start
        write(Line(t: 0, action: "start", detail: script, at: ISO8601DateFormatter().string(from: start)))
    }

    /// Something playback did during step `step`, and whether it worked.
    public func record(step: Int, _ action: String, _ detail: String, in app: String, ok: Bool = true) {
        write(Line(t: elapsed, step: step, action: action, detail: detail, app: app, ok: ok))
    }

    /// Closes the trace. A playback that is being stopped may still report; that is left out.
    public func ended(_ reason: String) {
        write(Line(t: elapsed, action: "end", detail: reason))
        over = true
    }

    /// Seconds since the start, to the millisecond.
    private var elapsed: Double {
        let start = start ?? now()
        self.start = start
        return (now().timeIntervalSince(start) * 1000).rounded() / 1000
    }

    private func write(_ line: Line) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard !over, let json = try? encoder.encode(line) else { return }
        append(String(decoding: json, as: UTF8.self), to: url)
    }
}

import Foundation

/// Appends one run's switches to a text file. App names only, never window titles.
public final class RunLog {
    public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Logs/Stiff.log")

    private let url: URL
    private var switches = 0
    private var waitReason: String?

    public init(url: URL = RunLog.defaultURL) {
        self.url = url
    }

    public func started(for seconds: TimeInterval) {
        let minutes = Int((seconds / 60).rounded())
        write("START \(minutes / 60)h \(minutes % 60)m")
    }

    public func switched(to app: String) {
        switches += 1
        waitReason = nil
        write("switch \(switches) -> \(app)")
    }

    /// Why no switch is happening. Safe to call repeatedly; a repeated reason is logged once.
    public func waiting(_ reason: String) {
        guard reason != waitReason else { return }
        waitReason = reason
        write("waiting: \(reason)")
    }

    /// The window was asked to come forward but didn't.
    public func failed(to app: String) {
        write("failed -> \(app)")
    }

    public func nextFile(in app: String, worked: Bool) {
        write("\(worked ? "next" : "no next") file in \(app)")
    }

    public func ended(_ reason: String) {
        write("END \(reason), switches: \(switches)")
    }

    private func write(_ message: String) {
        let time = Date().formatted(.verbatim(
            "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)",
            timeZone: .current, calendar: .init(identifier: .gregorian)))
        let line = Data("\(time)  \(message)\n".utf8)
        if let file = try? FileHandle(forWritingTo: url) {
            defer { try? file.close() }
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: line)
        } else {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? line.write(to: url)
        }
    }
}

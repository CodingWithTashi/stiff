import Foundation

/// One thing a script does in a code editor. None of them can change a file: there is no step
/// that types into the editor, clicks, or runs anything.
public enum Step: Equatable, CustomStringConvertible {
    /// Turns the scroll wheel `ticks` notches, down if positive, at `perSecond` notches a second.
    case scroll(ticks: Int, perSecond: Int)
    case pause(seconds: Double)
    case nextTab
    case previousTab
    /// Finds `name` with the editor's own file search and opens match number `result`.
    case openFile(name: String, result: Int)
    /// Moves to the next chosen editor window.
    case nextWindow

    public var description: String {
        switch self {
        case .scroll(let ticks, _): "scroll \(ticks > 0 ? "down" : "up") \(abs(ticks))"
        case .pause(let seconds): "pause \(String(format: "%g", seconds)) s"
        case .nextTab: "next tab"
        case .previousTab: "previous tab"
        case .openFile(let name, let result): result == 1 ? "open \(name)" : "open \(name), match \(result)"
        case .nextWindow: "next window"
        }
    }
}

/// Why a script was turned down, in words for whoever wrote it.
public struct ScriptError: Error, Equatable, CustomStringConvertible {
    public let description: String
}

/// Steps to play in order, with a fixed wait between them. The same script always plays the same way.
public struct Script: Equatable {
    /// Seconds between one step and the next.
    public let gap: Double
    public let steps: [Step]

    public init(gap: Double = 1, steps: [Step]) {
        self.gap = gap
        self.steps = steps
    }

    /// Reads a script from JSON, such as `{"gap": 1, "steps": [{"do": "scroll", "ticks": 30}]}`.
    public init(json: Data) throws {
        let file: File
        do {
            file = try JSONDecoder().decode(File.self, from: json)
        } catch {
            throw ScriptError(description: #"A script looks like {"steps": [{"do": "nextTab"}]}."# + place(of: error))
        }
        guard (1...200).contains(file.steps.count) else {
            throw ScriptError(description: "A script needs 1 to 200 steps.")
        }
        let gap = file.gap ?? 1
        guard (0...60).contains(gap) else { throw ScriptError(description: "gap must be from 0 to 60 seconds.") }
        self.gap = gap
        steps = try file.steps.enumerated().map { index, entry in
            do {
                return try entry.step()
            } catch let error as ScriptError {
                throw ScriptError(description: "Step \(index + 1): \(error)")
            }
        }
    }

    private struct File: Decodable {
        var gap: Double?
        var steps: [Entry]
    }

    private struct Entry: Decodable {
        var `do`: String
        var ticks: Int?
        var perSecond: Int?
        var seconds: Double?
        var name: String?
        var result: Int?

        func step() throws -> Step {
            switch `do` {
            case "scroll":
                guard let ticks, ticks != 0, (-500...500).contains(ticks) else {
                    throw ScriptError(description: "scroll needs ticks from -500 to 500, and not 0.")
                }
                let perSecond = perSecond ?? 10
                guard (1...60).contains(perSecond) else {
                    throw ScriptError(description: "perSecond must be from 1 to 60.")
                }
                return .scroll(ticks: ticks, perSecond: perSecond)
            case "pause":
                guard let seconds, seconds > 0, seconds <= 60 else {
                    throw ScriptError(description: "pause needs seconds, above 0 and at most 60.")
                }
                return .pause(seconds: seconds)
            case "nextTab": return .nextTab
            case "previousTab": return .previousTab
            case "openFile":
                guard let name, isFileName(name) else {
                    throw ScriptError(description: "openFile needs a file name made of letters, digits and . _ - /")
                }
                let result = result ?? 1
                guard (1...20).contains(result) else { throw ScriptError(description: "result must be from 1 to 20.") }
                return .openFile(name: name, result: result)
            case "nextWindow": return .nextWindow
            default: throw ScriptError(description: "there is no \"\(`do`)\" step.")
            }
        }
    }
}

/// Whether `text` can only be a file name or path. Editors give other characters in their search
/// box another meaning, such as ">" for commands in VS Code, so nothing else is ever typed.
public func isFileName(_ text: String) -> Bool {
    guard let first = text.first, text.count <= 100,
          first.isLetter || first.isNumber || first == "." || first == "_" else { return false }
    return text.allSatisfy { $0.isLetter || $0.isNumber || "._-/".contains($0) }
}

/// Where in the JSON a value was missing or of the wrong kind, if the error says.
private func place(of error: Error) -> String {
    let path: [CodingKey]
    switch error {
    case DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context): path = context.codingPath
    case DecodingError.keyNotFound(let key, let context): path = context.codingPath + [key]
    default: return ""
    }
    let names = path.map { key in key.intValue.map { "step \($0 + 1)" } ?? key.stringValue }
    return names.isEmpty ? "" : " Check \(names.joined(separator: ", "))."
}

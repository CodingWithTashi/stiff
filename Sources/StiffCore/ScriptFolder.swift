import Foundation

/// The folder the scripts are kept in. Every `.json` file in it is a script.
public struct ScriptFolder {
    public static let standard = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: "Library/Application Support/Stiff/Scripts")

    /// One of each step, to copy and change.
    static let sample = """
        {
          "gap": 1,
          "steps": [
            {"do": "scroll", "ticks": 20},
            {"do": "pause", "seconds": 2},
            {"do": "scroll", "ticks": -20, "perSecond": 20},
            {"do": "nextTab"},
            {"do": "scroll", "ticks": 10},
            {"do": "previousTab"},
            {"do": "openFile", "name": "README.md"},
            {"do": "nextWindow"}
          ]
        }

        """

    public let url: URL

    public init(url: URL = ScriptFolder.standard) {
        self.url = url
    }

    /// Makes the folder with a sample script in it. Does nothing once the folder is there.
    public func prepare() {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try? Data(Self.sample.utf8).write(to: url.appending(path: "sample.json"))
    }

    public func names() -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return files.filter { $0.hasSuffix(".json") }.sorted()
    }

    public func script(named name: String) throws -> Script {
        guard let json = try? Data(contentsOf: url.appending(path: name)) else {
            throw ScriptError(description: "Can't read \(name).")
        }
        return try Script(json: json)
    }
}

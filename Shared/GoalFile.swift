import Foundation

/// The goals live in one JSON file in the app group, which the app writes and the widget only reads.
enum GoalFile {
    static let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String ?? ""

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("goals.json")
    }

    /// nil means the file exists but could not be read, which callers must not treat as "no goals".
    static func load(from url: URL? = url) -> [Goal]? {
        guard let url else { return nil }
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([Goal].self, from: data)
    }

    static func save(_ goals: [Goal], to url: URL? = url) throws {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        // Readable after first unlock, so the widget keeps working on a locked phone.
        try JSONEncoder().encode(goals).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

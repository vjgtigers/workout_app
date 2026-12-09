import Foundation

/// Reads and writes the app's JSON document.
public struct DataFile {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    // Timestamps keep the default numeric form: ISO 8601 text would drop fractions of a second.
    public static func encode(_ data: AppData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(data)
    }

    public static func decode(_ bytes: Data) throws -> AppData {
        try JSONDecoder().decode(AppData.self, from: bytes)
    }

    /// Nil when nothing has been saved yet.
    public func load() throws -> AppData? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try DataFile.decode(Data(contentsOf: url))
    }

    public func save(_ data: AppData) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try DataFile.encode(data).write(to: url, options: .atomic)
    }

    /// Moves an unreadable document aside so it is never overwritten. Returns the new location.
    public func setAside(now: Date) throws -> URL {
        let backup = url.deletingLastPathComponent()
            .appendingPathComponent("unreadable-\(Int(now.timeIntervalSince1970))-\(url.lastPathComponent)")
        try FileManager.default.moveItem(at: url, to: backup)
        return backup
    }
}

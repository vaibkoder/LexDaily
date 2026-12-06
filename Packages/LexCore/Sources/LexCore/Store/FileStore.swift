import Foundation

/// Synchronous file I/O; each repository actor serialises its own files.
/// Files live under `root` (Application Support/LexDaily in the app; a temp dir in tests).
public struct FileStore: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    public func read<T: Decodable>(_ name: String, as type: T.Type) throws -> T? {
        let url = root.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try JSONCoding.decoder.decode(T.self, from: data)
    }

    public func write<T: Encodable>(_ name: String, _ v: T) throws {
        let url = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONCoding.encoder.encode(v)
        try data.write(to: url, options: .atomic)
    }

    /// Appends one JSON object followed by `\n`. Creates the file (and its parent directory) if needed.
    public func appendLine<T: Encodable>(_ name: String, _ v: T) throws {
        let url = root.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var data = try JSONCoding.encoder.encode(v)
        data.append(0x0A)
        if FileManager.default.fileExists(atPath: url.path) {
            let handle = try FileHandle(forUpdating: url)
            defer { try? handle.close() }
            let end = try handle.seekToEnd()
            // A torn last line (crash mid-write) must not swallow this record into the same line.
            if end > 0 {
                try handle.seek(toOffset: end - 1)
                if try handle.read(upToCount: 1) != Data([0x0A]) { data.insert(0x0A, at: 0) }
                try handle.seekToEnd()
            }
            try handle.write(contentsOf: data)
        } else {
            try data.write(to: url, options: .atomic)
        }
    }

    /// Reads a JSONL file, one decoded value per non-empty line. Missing file ⇒ [].
    public func readLines<T: Decodable>(_ name: String, as type: T.Type) throws -> [T] {
        let url = root.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let text = try String(contentsOf: url, encoding: .utf8)
        return try text.split(separator: "\n", omittingEmptySubsequences: true).map { line in
            try JSONCoding.decoder.decode(T.self, from: Data(line.utf8))
        }
    }

    /// Like `readLines`, but an undecodable line is skipped (and counted) instead of losing the whole
    /// file. Missing or unreadable file ⇒ ([], 0).
    func readLinesSkippingCorrupt<T: Decodable>(_ name: String, as type: T.Type) -> (values: [T], skipped: Int) {
        let url = root.appendingPathComponent(name)
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return ([], 0) }
        var values: [T] = []
        var skipped = 0
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            if let v = try? JSONCoding.decoder.decode(T.self, from: Data(line.utf8)) {
                values.append(v)
            } else {
                skipped += 1
            }
        }
        if skipped > 0 { NSLog("[Store] skipped %d undecodable line(s) in %@", skipped, name) }
        return (values, skipped)
    }

    public func setExcludedFromBackup(_ excluded: Bool) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var url = root
        var values = URLResourceValues()
        values.isExcludedFromBackup = excluded
        try url.setResourceValues(values)
    }

    public func wipe() throws {
        if FileManager.default.fileExists(atPath: root.path) {
            try FileManager.default.removeItem(at: root)
        }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
}

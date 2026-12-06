import Foundation
import SwiftUI
import UniformTypeIdentifiers
import LexCore

/// A JSON backup document for `fileExporter`/`fileImporter` (Settings' Export/Import, and A1's
/// "Restore from a backup").
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum BackupIO {
    /// Reads a security-scoped `fileImporter` URL and restores it into the repositories.
    static func restore(from url: URL, into repos: Repositories) async throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        try await BackupBundle.restore(data, into: repos)
    }

    static func exportFilename(now: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        return "lexdaily-backup-\(formatter.string(from: now))"
    }
}

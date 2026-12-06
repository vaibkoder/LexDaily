import SwiftUI
import UniformTypeIdentifiers

// Settings' backup card ("Include in iCloud Backup", Export/Import) plus the DEBUG demo-mode
// toggle.
struct SettingsBackupSection: View {
    @Binding var includeInICloudBackup: Bool
    var onToggleBackup: () -> Void
    var onExport: () -> Void
    var onImportPicked: (Result<URL, Error>) -> Void
    @Binding var isExporting: Bool
    @Binding var isImporting: Bool
    var exportData: Data?
    var exportFilename: String
    var importMessage: String?
    @Binding var demoModeOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("Backup").font(LexFont.heading).foregroundStyle(Color.lexText)
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Include in iCloud Backup").font(LexFont.body).foregroundStyle(Color.lexText)
                            Text("Off by default — your library and history stay on this device only.")
                                .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                        }
                        Spacer()
                        SwitchToggle(isOn: $includeInICloudBackup)
                    }
                    .onChange(of: includeInICloudBackup) { _, _ in onToggleBackup() }
                    Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                    HStack(spacing: 8) {
                        Button("Export backup", action: onExport).buttonStyle(.chunky(.ghost, size: .small))
                        Button("Import backup") { isImporting = true }.buttonStyle(.chunky(.ghost, size: .small))
                    }
                    if let importMessage {
                        Text(importMessage).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                    }
                }
            }
            #if DEBUG
            Card {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Demo mode").font(LexFont.body).foregroundStyle(Color.lexText)
                        Spacer()
                        SwitchToggle(isOn: $demoModeOn)
                    }
                    Text("Relaunch the app to apply.").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
            }
            .onChange(of: demoModeOn) { _, newValue in
                UserDefaults.standard.set(newValue, forKey: "lex.demoMode")
            }
            #endif
        }
        .fileExporter(isPresented: $isExporting, document: exportData.map(BackupDocument.init),
                      contentType: .json, defaultFilename: exportFilename) { _ in }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json], onCompletion: onImportPicked)
    }
}

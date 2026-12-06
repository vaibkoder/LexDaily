import SwiftUI
import UIKit
import LexCore

// S1: pushed from Me (route .settings). Pushed roots never create a NavigationStack.
struct SettingsHome: View {
    @Environment(AppServices.self) private var services

    @State private var loaded = false
    @State private var ackStatus: AcknowledgementStatus = .valid(daysLeft: 30)
    @State private var showAckSheet = false

    @State private var selectedAreas: Set<String> = []
    @State private var weeklyTargetDays = 5
    @State private var reminderTime = SettingsHome.time(hour: 8, minute: 15)
    @State private var weeklyDebriefOn = true
    @State private var showTimePicker = false

    @State private var provider: AIProvider = .anthropic
    @State private var maskedKey: String?
    @State private var keyInput = ""
    @State private var testState: SettingsKeyTestState = .idle

    @State private var includeInICloudBackup = false
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportData: Data?
    @State private var importMessage: String?

    @State private var demoModeOn = UserDefaults.standard.bool(forKey: "lex.demoMode")

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.xl) {
                    SettingsProviderSection(provider: provider, onSelect: selectProvider)
                    SettingsAPIKeySection(provider: provider, maskedKey: maskedKey, keyInput: $keyInput, testState: testState,
                                          onPaste: pasteKey, onSave: saveKey, onRemove: removeKey, onTest: testKey)
                    SettingsPracticeSection(selectedAreas: $selectedAreas, weeklyTargetDays: $weeklyTargetDays,
                                            reminderTime: $reminderTime, weeklyDebriefOn: $weeklyDebriefOn,
                                            showTimePicker: $showTimePicker, onChange: persistPractice)
                    SettingsAcknowledgementSection(status: ackStatus, onRenew: { showAckSheet = true })
                        .id("ack")
                    SettingsBackupSection(includeInICloudBackup: $includeInICloudBackup,
                                          onToggleBackup: persistBackupToggle, onExport: exportBackup,
                                          onImportPicked: importBackup, isExporting: $isExporting,
                                          isImporting: $isImporting, exportData: exportData,
                                          exportFilename: BackupIO.exportFilename(now: services.clock.now),
                                          importMessage: importMessage, demoModeOn: $demoModeOn)
                    SettingsAboutSection(provider: provider)
                }
                .padding(LexSpacing.gutter)
            }
            .background(Color.lexBoard.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .task { await load(scrollTo: proxy) }
        }
        .sheet(isPresented: $showAckSheet) {
            AcknowledgementSheet(onDone: {
                showAckSheet = false
                Task { await loadAck() }
            })
        }
    }

    private func load(scrollTo proxy: ScrollViewProxy) async {
        await load()
        // `-screen SET:ackLapsed`: scroll the acknowledgement card into view for evidence —
        // automated screenshots can't tap or scroll.
        if LaunchArgs.screen?.tag == "SET:ackLapsed" {
            withAnimation { proxy.scrollTo("ack", anchor: .top) }
        }
    }

    private func load() async {
        let settings = await services.repos.settings.settings()
        selectedAreas = Set(settings.areas)
        weeklyTargetDays = settings.weeklyTargetDays
        reminderTime = Self.time(hour: settings.reminderHour ?? 8, minute: settings.reminderMinute ?? 15)
        weeklyDebriefOn = settings.weeklyDebrief != nil
        includeInICloudBackup = settings.includeInICloudBackup
        provider = settings.provider

        // `-screen SET:key`: seed a demo key purely so the masked-key display has evidence.
        #if DEBUG
        if services.isDemo, LaunchArgs.screen?.tag == "SET:key" {
            try? services.keys.setAPIKey("sk-ant-demo00000001234")
        }
        #endif
        refreshMaskedKey()
        await loadAck()
        loaded = true
        ScreenReady.log(["SET"])
    }

    private func loadAck() async {
        // `-screen SET:ackLapsed`: a display-only override — there's no repository call to force
        // a real acknowledgement into the past.
        if LaunchArgs.screen?.tag == "SET:ackLapsed" {
            ackStatus = .lapsed(daysAgo: 5)
        } else {
            let ack = await services.repos.settings.currentAck()
            ackStatus = AcknowledgementStatus.compute(ack: ack, now: services.clock.now)
        }
    }

    private func refreshMaskedKey() {
        guard let key = services.keys.apiKey(for: provider), !key.isEmpty else { maskedKey = nil; return }
        maskedKey = provider.keyPlaceholder + String(key.suffix(4))
    }

    // MARK: Provider (ADR-0003)

    /// Switching provider swaps which key is shown and tested; an acknowledgement only covers the
    /// provider it was given for, so a missing one is asked for straight away.
    private func selectProvider(_ p: AIProvider) {
        guard p != provider else { return }
        provider = p
        keyInput = ""
        testState = .idle
        refreshMaskedKey()
        Task {
            await services.repos.settings.update { $0.aiProvider = p }
            await loadAck()
            if await services.repos.settings.currentAck() == nil { showAckSheet = true }
        }
    }

    // MARK: API key

    private func pasteKey() {
        keyInput = UIPasteboard.general.string ?? keyInput
    }

    private func saveKey() {
        let trimmed = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            try services.keys.setAPIKey(trimmed, for: provider)
            keyInput = ""
            testState = .idle
            refreshMaskedKey()
        } catch {
            NSLog("[Settings] key save failed: %@", String(describing: error))
        }
    }

    private func removeKey() {
        try? services.keys.setAPIKey(nil, for: provider)
        refreshMaskedKey()
        testState = .idle
    }

    private func testKey() {
        testState = .testing
        Task {
            do {
                try await services.ai.ping()
                testState = .ok
            } catch {
                testState = .failed(Self.describe(error, provider: provider))
            }
        }
    }

    private static func describe(_ error: Error, provider: AIProvider) -> String {
        switch error as? AIError {
        case .noKey: return "No \(provider.displayName) key saved."
        case .acknowledgementLapsed: return "Needs a current acknowledgement for \(provider.displayName) (below)."
        case .offline: return "You're offline."
        case .rateLimited: return "Rate limited — try again shortly."
        case .server(let message): return message
        case .badOutput: return "Unexpected response."
        case .none: return "Couldn't reach the AI provider."
        }
    }

    // MARK: Practice

    private func persistPractice() {
        let hour = Calendar.current.component(.hour, from: reminderTime)
        let minute = Calendar.current.component(.minute, from: reminderTime)
        let areas = Taxonomy.areas.map(\.key).filter(selectedAreas.contains)
        let targetDays = weeklyTargetDays
        let debrief: DebriefCadence? = weeklyDebriefOn ? DebriefCadence(weekday: 6, hour: 17, minute: 30) : nil
        Task {
            await services.repos.settings.update {
                $0.areas = areas
                $0.weeklyTargetDays = targetDays
                $0.reminderHour = hour
                $0.reminderMinute = minute
                $0.weeklyDebrief = debrief
            }
            await ReminderScheduling.sync(services)
        }
    }

    // MARK: Backup

    private func persistBackupToggle() {
        let include = includeInICloudBackup
        Task {
            await services.repos.settings.update { $0.includeInICloudBackup = include }
            try? services.store.setExcludedFromBackup(!include)
        }
    }

    private func exportBackup() {
        Task {
            do {
                exportData = try await BackupBundle.export(services.repos)
                isExporting = true
            } catch {
                NSLog("[Settings] export failed: %@", String(describing: error))
            }
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            Task {
                do {
                    try await BackupIO.restore(from: url, into: services.repos)
                    importMessage = "Backup restored."
                    await load()
                } catch {
                    importMessage = "Couldn't restore that backup."
                    NSLog("[Settings] import failed: %@", String(describing: error))
                }
            }
        case .failure(let error):
            importMessage = error.localizedDescription
        }
    }

    private static func time(hour: Int, minute: Int) -> Date {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }
}

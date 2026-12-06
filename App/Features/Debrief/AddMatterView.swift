import SwiftUI
import LexCore

// D2:add — a plain form for a new matter (00-master.md "Prototype gaps: decisions": the prototype
// doesn't model this screen; built in the app's own style). Codename only — matters are codenames only
// (README invariant 5); a real client name only ever lives in the alias list.
struct AddMatterView: View {
    let onSaved: (Matter) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppServices.self) private var services
    @State private var aliases: [AliasEntry] = []

    @State private var codename = ""
    @State private var dealType = ""
    @State private var side = ""
    @State private var cadenceOn = true
    @State private var weekday = 6   // 1 = Sun … 7 = Sat; 6 = Friday
    @State private var time = AddMatterView.defaultTime
    @State private var quietDaysOn = true
    @State private var quietDays = 7
    @State private var showTimePicker = false

    private static var defaultTime: Date {
        Calendar.current.date(bySettingHour: 17, minute: 30, second: 0, of: Date()) ?? Date()
    }

    private let weekdayNames = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    Card {
                        VStack(alignment: .leading, spacing: LexSpacing.md) {
                            fieldRow("Codename") {
                                TextField("e.g. Project Falcon", text: $codename).multilineTextAlignment(.trailing)
                            }
                            divider
                            fieldRow("Deal type") {
                                TextField("e.g. SaaS MSA", text: $dealType).multilineTextAlignment(.trailing)
                            }
                            divider
                            fieldRow("Side") {
                                TextField("e.g. Customer side", text: $side).multilineTextAlignment(.trailing)
                            }
                        }
                    }

                    if codenameIsRealName {
                        WarnBox(text: "This codename matches a real name on your alias list. Matters are "
                                + "codenames only — pick a different codename.")
                    }

                    Card {
                        VStack(alignment: .leading, spacing: LexSpacing.md) {
                            HStack {
                                Text("Weekly debrief").font(LexFont.body).foregroundStyle(Color.lexText)
                                Spacer()
                                SwitchToggle(isOn: $cadenceOn)
                            }
                            if cadenceOn {
                                divider
                                HStack {
                                    Menu {
                                        ForEach(1...7, id: \.self) { day in
                                            Button(weekdayNames[day]) { weekday = day }
                                        }
                                    } label: {
                                        Label(weekdayNames[weekday], systemImage: "chevron.up.chevron.down")
                                            .font(LexFont.body).foregroundStyle(Color.lexBlueText)
                                    }
                                    Spacer()
                                    Button { showTimePicker = true } label: {
                                        Pill(time.formatted(date: .omitted, time: .shortened))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            divider
                            HStack {
                                Text("Nudge after quiet days").font(LexFont.body).foregroundStyle(Color.lexText)
                                Spacer()
                                SwitchToggle(isOn: $quietDaysOn)
                            }
                            if quietDaysOn {
                                Stepper("\(quietDays) days", value: $quietDays, in: 1...30)
                                    .font(LexFont.body).foregroundStyle(Color.lexText)
                            }
                        }
                    }

                    Button("Save") { save() }
                        .buttonStyle(.chunky(canSave ? .blue : .disabled))
                        .disabled(!canSave)
                }
                .padding(LexSpacing.gutter)
            }
            .background(Color.lexBoard)
            .navigationTitle("Add a matter")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(isPresented: $showTimePicker) {
                NavigationStack {
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel).labelsHidden().padding()
                        .navigationTitle("Debrief time")
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { showTimePicker = false } }
                        }
                }
                .presentationDetents([.medium])
            }
            .screenReady("D2")
            .task { aliases = await services.repos.matters.aliases() }
        }
    }

    /// Invariant 5: a codename containing an alias's real name would put it in notifications.
    private var codenameIsRealName: Bool { containsAlias(codename) }

    private func containsAlias(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !aliases.isEmpty else { return false }
        return Redactor.redact(t, aliases: aliases, extraTerms: [], keepOriginal: [])
            .replacements.contains { $0.kind == .alias }
    }

    /// Deal type and side are free text too: the alias pass runs on them before they're stored.
    private func aliased(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        return Redactor.redact(t, aliases: aliases, extraTerms: [], keepOriginal: []).redacted.value
    }

    private var canSave: Bool { !codename.trimmingCharacters(in: .whitespaces).isEmpty && !codenameIsRealName }

    private var divider: some View { Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard) }

    @ViewBuilder
    private func fieldRow<Trailing: View>(_ label: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(label).font(LexFont.button.weight(.black)).textCase(nil).foregroundStyle(Color.lexText)
            Spacer()
            trailing()
        }
    }

    private func save() {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
        let cadence = cadenceOn
            ? DebriefCadence(weekday: weekday, hour: comps.hour ?? 17, minute: comps.minute ?? 30)
            : nil
        let matter = Matter(id: "matter-\(UUID().uuidString.lowercased())",
                            codename: codename.trimmingCharacters(in: .whitespaces),
                            dealType: aliased(dealType),
                            side: aliased(side),
                            cadence: cadence, quietDays: quietDaysOn ? quietDays : nil, active: true)
        onSaved(matter)
    }
}

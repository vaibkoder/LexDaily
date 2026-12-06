import SwiftUI

// Settings' practice section: weekly target, nudge time, weekly debrief and the A2 area tiles.
struct SettingsPracticeSection: View {
    @Binding var selectedAreas: Set<String>
    @Binding var weeklyTargetDays: Int
    @Binding var reminderTime: Date
    @Binding var weeklyDebriefOn: Bool
    @Binding var showTimePicker: Bool
    var onChange: () -> Void

    private let options: [(days: Int, subtitle: String)] = [(3, "Steady"), (5, "Serious"), (7, "Intense")]

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.md) {
            Text("Practice").font(LexFont.heading).foregroundStyle(Color.lexText)
            VStack(spacing: 8) {
                ForEach(options, id: \.days) { option in
                    Button {
                        weeklyTargetDays = option.days
                        onChange()
                    } label: {
                        GoalOption(title: "\(option.days) a week", subtitle: option.subtitle,
                                  isOn: weeklyTargetDays == option.days)
                    }
                    .buttonStyle(.plain)
                }
            }
            Card {
                VStack(spacing: 12) {
                    HStack {
                        Text("Nudge me at").font(LexFont.body).foregroundStyle(Color.lexText)
                        Spacer()
                        Button { showTimePicker = true } label: {
                            Pill(reminderTime.formatted(date: .omitted, time: .shortened))
                        }
                        .buttonStyle(.plain)
                    }
                    Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                    HStack {
                        Text("Friday matter debrief").font(LexFont.body).foregroundStyle(Color.lexText)
                        Spacer()
                        SwitchToggle(isOn: $weeklyDebriefOn)
                    }
                }
            }
            .onChange(of: weeklyDebriefOn) { _, _ in onChange() }
            .onChange(of: reminderTime) { _, _ in onChange() }
            Text("Practice areas").font(LexFont.button).foregroundStyle(Color.lexTextSecondary)
            AreaTileGrid(selected: $selectedAreas)
                .onChange(of: selectedAreas) { _, _ in onChange() }
        }
        .sheet(isPresented: $showTimePicker) {
            NavigationStack {
                DatePicker("Nudge time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .padding()
                    .navigationTitle("Nudge me at")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showTimePicker = false }
                        }
                    }
            }
            .presentationDetents([.medium])
        }
    }
}

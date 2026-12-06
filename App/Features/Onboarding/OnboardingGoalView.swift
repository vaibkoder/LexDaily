import SwiftUI

// A3 Weekly goal (screens.md): weekly session target, nudge time and the Friday debrief opt-in.
struct OnboardingGoalView: View {
    @Binding var weeklyTargetDays: Int
    @Binding var reminderTime: Date
    @Binding var weeklyDebriefOn: Bool
    @Binding var showTimePicker: Bool
    var onBack: () -> Void
    var onContinue: () -> Void

    private let options: [(days: Int, subtitle: String)] = [(3, "Steady"), (5, "Serious"), (7, "Intense")]

    var body: some View {
        VStack(spacing: LexSpacing.lg) {
            TopBar(leading: .back, onLeading: onBack, progress: 0.5)
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    LexTalkRow(text: "How many 15-minute sessions a week?")
                    VStack(spacing: 8) {
                        ForEach(options, id: \.days) { option in
                            Button { weeklyTargetDays = option.days } label: {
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
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Friday matter debrief").font(LexFont.body).foregroundStyle(Color.lexText)
                                    Text("Talk through active matters.").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                                }
                                Spacer()
                                SwitchToggle(isOn: $weeklyDebriefOn)
                            }
                        }
                    }
                }
            }
            Button("Continue", action: onContinue).buttonStyle(.chunky(.green))
        }
        .padding(LexSpacing.gutter)
        .background(Color.lexBoard.ignoresSafeArea())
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
        .screenReady("A3")
    }
}

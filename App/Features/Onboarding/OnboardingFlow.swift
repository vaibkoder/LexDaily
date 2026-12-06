import SwiftUI
import LexCore

// S1: lane A (A1 Welcome → A4 acknowledgement). RootView's onFinish sets
// settings.onboarded = true. `-screen A2/A3/A4[:state]` jumps straight to that step/state
// for automated screenshots (architecture §14).
enum OnboardingStep { case welcome, areas, goal, acknowledge }

struct OnboardingFlow: View {
    let onFinish: () -> Void
    @Environment(AppServices.self) private var services

    @State private var step: OnboardingStep
    @State private var selectedAreas: Set<String>
    @State private var weeklyTargetDays = 5
    @State private var reminderTime = OnboardingFlow.time(hour: 8, minute: 15)
    @State private var weeklyDebriefOn = true
    @State private var showTimePicker: Bool
    @State private var ack1: Bool
    @State private var ack2: Bool
    @State private var ack3: Bool

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
        let screen = LaunchArgs.screen
        _step = State(initialValue: Self.step(for: screen))
        let noAreas = screen?.id == "A2" && screen?.state == "none"
        _selectedAreas = State(initialValue: noAreas ? [] : Set(Taxonomy.defaultAreaKeys))
        _showTimePicker = State(initialValue: screen?.id == "A3" && screen?.state == "picker")
        let ready = screen?.id == "A4" && screen?.state == "ready"
        _ack1 = State(initialValue: ready)
        _ack2 = State(initialValue: ready)
        _ack3 = State(initialValue: ready)
    }

    var body: some View {
        Group {
            switch step {
            case .welcome:
                OnboardingWelcomeView(onGetStarted: { withAnimation { step = .areas } }, onFinish: onFinish)
            case .areas:
                OnboardingAreasView(selected: $selectedAreas,
                                    onBack: { withAnimation { step = .welcome } },
                                    onContinue: areasContinue)
            case .goal:
                OnboardingGoalView(weeklyTargetDays: $weeklyTargetDays, reminderTime: $reminderTime,
                                   weeklyDebriefOn: $weeklyDebriefOn, showTimePicker: $showTimePicker,
                                   onBack: { withAnimation { step = .areas } }, onContinue: goalContinue)
            case .acknowledge:
                OnboardingAcknowledgeView(ack1: $ack1, ack2: $ack2, ack3: $ack3,
                                          renewalDate: services.clock.now.addingTimeInterval(30 * 86_400),
                                          onBack: { withAnimation { step = .goal } },
                                          onAcknowledge: acknowledge)
            }
        }
        .background(Color.lexBoard.ignoresSafeArea())
    }

    private func areasContinue() {
        Task {
            let areas = Taxonomy.areas.map(\.key).filter(selectedAreas.contains)
            await services.repos.settings.update { $0.areas = areas }
            withAnimation { step = .goal }
        }
    }

    private func goalContinue() {
        let hour = Calendar.current.component(.hour, from: reminderTime)
        let minute = Calendar.current.component(.minute, from: reminderTime)
        let targetDays = weeklyTargetDays
        let debrief: DebriefCadence? = weeklyDebriefOn ? DebriefCadence(weekday: 6, hour: 17, minute: 30) : nil
        Task {
            await services.repos.settings.update {
                $0.weeklyTargetDays = targetDays
                $0.reminderHour = hour
                $0.reminderMinute = minute
                $0.weeklyDebrief = debrief
            }
            // Demo mode never requests notification permission.
            if !services.isDemo {
                _ = await services.notifier.requestAuthorization()
            }
            await ReminderScheduling.sync(services)
            withAnimation { step = .acknowledge }
        }
    }

    private func acknowledge() {
        Task {
            await services.repos.settings.acknowledge(at: services.clock.now)
            onFinish()
        }
    }

    private static func step(for screen: LaunchScreen?) -> OnboardingStep {
        switch screen?.id {
        case "A2": return .areas
        case "A3": return .goal
        case "A4": return .acknowledge
        default: return .welcome
        }
    }

    fileprivate static func time(hour: Int, minute: Int) -> Date {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }
}

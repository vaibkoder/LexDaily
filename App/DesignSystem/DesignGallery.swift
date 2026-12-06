import Foundation
import SwiftUI

// D1 — the design-system gallery, shown with `-gallery`. Every Shared Component
// in every variant, plus the 3 Lex poses, so the whole kit can be seen at a glance.
//
// The gallery is one long scroll; for automated screenshots (no tapping or scrolling), it
// reads its own `-galleryPage N` launch argument (0...4) to show one section per screenshot,
// alongside the usual `-gallery` full scroll for a human looking at it live in Xcode/simulator.
struct DesignGallery: View {
    @State private var answerText = ""
    @State private var toggleOn = true
    @State private var toggleOff = false
    @State private var checked = true

    private var page: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-galleryPage"), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if page == nil || page == 0 { tokensAndButtonsSection }
                if page == nil || page == 1 { cardsAndTilesSection }
                if page == nil || page == 2 { feedbackAndInputSection }
                if page == nil || page == 3 { progressAndStatsSection }
                if page == nil || page == 4 { navAndMiscSection }
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .onAppear {
            NSLog("[Screen] ready gallery%@", page.map { ":\($0)" } ?? "")
        }
    }

    // MARK: Page 0 — tokens, buttons, mascot

    private var tokensAndButtonsSection: some View {
        section("Mascot & buttons") {
            HStack(spacing: 16) {
                LexMascot(pose: .default, size: 72)
                LexMascot(pose: .wow, size: 72)
                LexMascot(pose: .think, size: 72)
            }
            LexTalkRow(text: "What do you need to stay sharp on?")
            VStack(spacing: 10) {
                Button("Primary") {}.buttonStyle(.chunky(.green))
                Button("Blue") {}.buttonStyle(.chunky(.blue))
                Button("Orange") {}.buttonStyle(.chunky(.orange))
                Button("Red") {}.buttonStyle(.chunky(.red))
                Button("Secondary") {}.buttonStyle(.chunky(.ghost))
                Button("Disabled") {}.buttonStyle(.chunky(.disabled))
                Button("Small") {}.buttonStyle(.chunky(.blue, size: .small))
            }
        }
    }

    // MARK: Page 1 — cards & tiles

    private var cardsAndTilesSection: some View {
        section("Cards & tiles") {
            Card { Text("Plain card").font(LexFont.body) }
            Card(chunky: true) { Text("Chunky card (b4)").font(LexFont.body) }
            HStack(spacing: 8) {
                LexTile(icon: "scalemass", label: "Contract", tint: .lexBlue, isOn: true)
                LexTile(icon: "shield", label: "Data protection", tint: .lexGreen, isOn: false)
            }
            GoalOption(title: "5 a week", subtitle: "Serious", isOn: true)
            GoalOption(title: "3 a week", subtitle: "Steady", isOn: false)
            OptionRow(letter: "A", text: "Passing off", state: .idle)
            OptionRow(letter: "B", text: "Negligent misstatement", state: .correct)
            OptionRow(letter: "C", text: "Contractual breach", state: .dim)
            DocClauseCard(caption: "Clause under review", text: "The Supplier's liability shall not exceed the fees paid.", accent: .red)
            DocClauseCard(caption: "Wording that landed", text: "Each party's liability is capped at fees paid in the prior 12 months.", accent: .green)
            NuggetCard(title: "Capping liability at 12 months' fees", tags: ["Contract", "Matter: Falcon"], meta: "Logged 2 days ago · 3 practice Qs")
            NuggetExtractionCard(quote: "We agreed to cap it at twelve months' fees, not the contract value.", timestamp: "04:12", onEdit: {}, onKeep: {})
            MatterCard(codename: "Project Falcon", tags: ["Contract", "Active"], lastDebriefMeta: "Last debrief 6 days ago", onMic: {})
            SourceRow(typeTag: "ACT", title: "Personal Data Protection Act 2012", jurisdiction: "Singapore", asAt: "2024-01", questionCount: 14)
            SourceRow(typeTag: "BOOK", title: "Example Textbook (2012 ed.)", jurisdiction: "Singapore", asAt: "2012-01", questionCount: 0, currency: .stale, heldBackNote: "Questions from it are held back until refreshed.")
        }
    }

    // MARK: Page 2 — feedback & input

    private var feedbackAndInputSection: some View {
        section("Feedback & input") {
            FeedbackSheet(tone: .green, title: "Correct!", message: "Every key point matched your source.", action: {})
            FeedbackSheet(tone: .orange, title: "Partial credit", message: "You got 2 of 3 key points.", action: {})
            FeedbackSheet(tone: .red, title: "Not quite", message: "This answer missed the grounding source.", action: {})
            KeyPointList(rows: [
                RubricRow(text: "Identifies the consent exception", state: .hit, citations: [(source: "PDPA", locator: "s 13")]),
                RubricRow(text: "Notes the notification duty", state: .miss),
                RubricRow(text: "Cites the relevant timeline", state: .neutral),
            ])
            HStack(spacing: 6) {
                CitationChip(sourceLabel: "PDPA", locator: "s 24")
                CitationChip(sourceLabel: "PDPA", locator: "s 24", isHighlighted: true)
            }
            QuoteBlock(text: "An organisation must not transfer personal data outside Singapore unless comparable protection applies.", highlighted: "comparable protection")
            TextAreaAnswer(text: $answerText, onDictate: {})
            RateButtons(onRate: { _ in })
            HStack(spacing: 16) {
                SwitchToggle(isOn: $toggleOn)
                SwitchToggle(isOn: $toggleOff)
            }
            CheckboxRow(text: "I understand this app is not a source of law.", isChecked: $checked)
            RedactionDiff(original: "Acme Holdings", placeholder: "[MATTER: Falcon]")
            WarnBox(text: "This source is 12 years old. Questions from it will say \u{201c}check currency\u{201d}.")
        }
    }

    // MARK: Page 3 — progress & stats

    private var progressAndStatsSection: some View {
        section("Progress & stats") {
            ProgressBar(progress: 0.4)
            ProgressBar(progress: 0.75, tint: .lexOrange)
            HStack(spacing: 20) {
                StreakFlame(days: 12, style: .small)
                StreakFlame(days: 12, style: .large)
            }
            WeekStreakRow(days: [.hit, .hit, .hit, .paused, .current, .empty, .empty])
            RhythmStrip(weeks: fixedRhythm)
            HStack(spacing: 8) {
                FreshnessMapTile(label: "PDPA", percent: 82)
                FreshnessMapTile(label: "IP", percent: 51)
                FreshnessMapTile(label: "Torts", percent: 18)
            }
            HStack(spacing: 8) {
                ScoreTile(value: "92%", label: "Freshness", tint: .lexGreen)
                ScoreTile(value: "4/5", label: "Key points", tint: .lexBlue)
                ScoreTile(value: "12m", label: "Time", tint: .lexOrange)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                StatTile(icon: "flame.fill", value: "23", label: "Day streak")
                StatTile(icon: "checkmark.seal.fill", value: "412", label: "Reviews")
            }
            UnitHeaderBanner(title: "Data protection", subtitle: "12 concepts · 4 fresh", tint: .lexGreen)
            UnitHeaderBanner(title: "Gambling", subtitle: "", isLocked: true)
            QuestCard(icon: "book.fill", label: "Log 2 nuggets", progress: 1, isDone: true)
            QuestCard(icon: "flame.fill", label: "3 sessions this week", progress: 0.66, isDone: false)
        }
    }

    private var fixedRhythm: [[RhythmStrip.Level]] {
        let pattern: [RhythmStrip.Level] = [.empty, .level1, .level2, .paused, .level1, .empty, .level2]
        return (0..<12).map { w in (0..<7).map { d in pattern[(w + d) % pattern.count] } }
    }

    // MARK: Page 4 — nav & misc

    private var navAndMiscSection: some View {
        section("Navigation & misc") {
            TopBar(leading: .close, onLeading: {}, progress: 0.4, clockText: "4:12")
            TopBar(leading: .back, onLeading: {}, progress: 0.5)
            TopBar(leading: .back, onLeading: {}, progress: nil, title: "Settings")
            VStack(spacing: 0) {
                ListRow(label: "Library", action: {})
                ListRow(label: "Sprint", value: "Off", action: {})
            }
            HStack(spacing: 24) {
                MicButton(style: .small, action: {})
                MicButton(style: .large, isRecording: true, action: {})
                FAB(action: {})
            }
            HStack(spacing: 8) {
                Badge.currency(.current)
                Badge.currency(.check)
                Badge.currency(.stale)
                Badge("Hypothetical", tint: .lexBlueText, tintLight: .lexBlueLight)
            }
            HStack(spacing: 6) {
                Pill("Sure", isOn: true)
                Pill("Think so")
                Pill("Guessing")
            }
            HStack(spacing: 20) {
                PathNodeView(state: .new, label: "New")
                PathNodeView(state: .fresh, label: "Contract")
                PathNodeView(state: .current, label: "Refresh")
                PathNodeView(state: .rusty, label: "Needs a refresh")
                PathNodeView(state: .mastered, label: "Mastered")
            }
            galleryTabBarPreview
            SwipeCardStack(items: swipeDemoItems, content: { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title).font(LexFont.body).foregroundStyle(Color.lexText)
                    Text("Swipe to triage").font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }
                .padding()
                .frame(width: 220, height: 120, alignment: .topLeading)
            }, onSwipe: { _, _ in })
            .frame(height: 140)
            ZStack {
                Color.lexSurface
                ConfettiOverlay()
            }
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        }
    }

    private struct SwipeDemoItem: Identifiable {
        let id: Int
        let title: String
    }

    private var swipeDemoItems: [SwipeDemoItem] {
        [SwipeDemoItem(id: 1, title: "Keep 'consent exception'?"), SwipeDemoItem(id: 2, title: "Keep 'notification duty'?")]
    }

    private var galleryTabBarPreview: some View {
        struct TabPreview: View {
            @State var tab = LexTab.learn
            var body: some View { LexTabBar(selection: $tab) }
        }
        return TabPreview()
    }

    // MARK: Layout

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(LexFont.heading)
                .foregroundStyle(Color.lexText)
            content()
        }
    }
}

#Preview {
    DesignGallery()
}

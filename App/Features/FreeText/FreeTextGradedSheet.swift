import SwiftUI
import LexCore

// S3/RD3 — B5 "Graded with sources", reused by B6 (clause clinic) and B7 (explain it). One scroll view,
// top to bottom: result summary → main takeaway → the learner's submitted answer → the assessment of
// every key point against the sources → how the sources put it → currency. A compact fixed footer holds
// Continue (primary) and Dispute / Report (secondary); the scroll content sits above it (safe-area inset).
// Invariant 1: the grader's free-text feedback is never shown — only rubric points, the learner's own
// words the grader matched, and verified source quotes.

struct FreeTextGradedSheet: View {
    var question: Question
    var state: FreeTextGradeState
    /// The redacted text the learner sent for grading.
    var submittedAnswer: String?
    var sources: [String: Source]
    var onToggleHit: (Int) -> Void
    var onDispute: () -> Void
    var onFlag: (FlagReason) -> Void
    var onContinue: () -> Void
    /// DEBUG `-screen` states: open this citation's detail sheet / start scrolled to a section
    /// (`"assessment"`, `"point-<index>"` or `"end"`).
    var initialCitationId: String?
    var initialScrollTarget: String?

    @State private var openCitation: FreeTextOpenCitation?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var total: Int { question.rubric.count }
    private var correctionCount: Int { state.corrections.keys.filter { !state.hits.contains($0) }.count }

    var body: some View {
        ScrollViewReader { proxy in
            scroll
                .task {
                    guard let target = initialScrollTarget else { return }
                    try? await Task.sleep(for: .milliseconds(400))
                    proxy.scrollTo(target, anchor: target == "end" ? .bottom : .top)
                }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            // Scrolled text never shows through the status bar (the background fills the top safe area).
            Color.clear.frame(height: 0).background(Color.lexBackground)
        }
        .sheet(item: $openCitation) { item in
            FreeTextCitationDetail(citation: item.citation, source: sources[item.citation.source],
                                   onDone: { openCitation = nil })
        }
        .onAppear {
            if let id = initialCitationId, let c = question.citations.first(where: { $0.id == id }) { open(c) }
        }
    }

    private var scroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    FreeTextResultSummary(hits: state.hits.count, total: total, isSelfGraded: state.isSelfGraded,
                                          corrections: state.isSelfGraded ? 0 : correctionCount,
                                          overridden: state.overridden)
                    FreeTextTakeaway(question: question, hits: state.hits, corrections: state.corrections,
                                     isSelfGraded: state.isSelfGraded,
                                     sources: sources, onOpenCitation: open)
                }
                if let submittedAnswer, !submittedAnswer.isEmpty {
                    submitted(submittedAnswer)
                }
                assessment.id("assessment")
                modelAnswer
                section("Currency") {
                    FreeTextCurrencyNote(question: question, sources: sources)
                }
                if typeSize.isAccessibilitySize { footer(.actionsOnly) }
                Color.clear.frame(height: 1).id("end")
            }
            .padding(LexSpacing.gutter)
            .padding(.bottom, LexSpacing.lg)
        }
        .background(Color.lexBackground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer(typeSize.isAccessibilitySize ? .continueOnly : .full)
        }
    }

    private func footer(_ part: FreeTextReviewFooter.Part) -> some View {
        FreeTextReviewFooter(isSelfGraded: state.isSelfGraded, disputed: state.disputed, flag: state.flag,
                             onDispute: onDispute, onFlag: onFlag, onContinue: onContinue, part: part)
    }

    private func open(_ citation: Citation) {
        openCitation = FreeTextOpenCitation(citation: citation)
    }

    // MARK: - Sections

    private func submitted(_ text: String) -> some View {
        section("Your answer", caption: "What you submitted, after anonymisation") {
            Text(text)
                .lexReadingStyle()
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.lexSurface2, in: RoundedRectangle(cornerRadius: LexRadius.sm, style: .continuous))
        }
    }

    private var assessment: some View {
        section("Assessment — against your sources",
                caption: state.isSelfGraded ? "You're marking this yourself: tick each point you covered."
                                            : "Each key point, checked against your answer by AI.") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(question.rubric.enumerated()), id: \.offset) { index, point in
                    if index > 0 { Divider().padding(.vertical, 14) }
                    FreeTextRubricRow(
                        point: point,
                        citations: question.citations.filter { point.cites.contains($0.id) },
                        sources: sources,
                        status: status(index),
                        evidence: state.hits.contains(index) ? state.evidence[index] : state.corrections[index],
                        isSelfGraded: state.isSelfGraded,
                        onToggle: { onToggleHit(index) },
                        onOpenCitation: open)
                    .id("point-\(index)")
                }
            }
        }
    }

    private var modelAnswer: some View {
        section("How your sources put it") {
            Text(question.modelAnswer)
                .lexReadingStyle()
                .foregroundStyle(Color.lexText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func status(_ index: Int) -> FreeTextPointStatus {
        if state.hits.contains(index) { return .covered }
        if state.isSelfGraded { return .unticked }
        return state.corrections[index] != nil ? .needsCorrection : .missing
    }

    private func section(_ title: String, caption: String? = nil,
                         @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(LexFont.subheading)
                    .foregroundStyle(Color.lexText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let caption {
                    Text(caption)
                        .font(LexFont.metaReading)
                        .foregroundStyle(Color.lexTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content()
        }
    }
}

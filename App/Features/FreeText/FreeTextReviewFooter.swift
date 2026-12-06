import SwiftUI
import LexCore

// RD3 — the review's fixed footer: Continue is the one primary button, full width; "Dispute grade" and
// "Report question" are distinct secondary text buttons with their own icons. Both record onto the
// item's outcome, which is saved when the learner continues — the copy says so, nothing more.

struct FreeTextReviewFooter: View {
    var isSelfGraded: Bool
    var disputed: Bool
    var flag: FlagReason?
    var onDispute: () -> Void
    var onFlag: (FlagReason) -> Void
    var onContinue: () -> Void
    /// `.full`: secondary row + Continue (the fixed footer). At accessibility text sizes the sheet splits
    /// it: `.continueOnly` stays fixed and `.actionsOnly` scrolls at the end of the review, so the fixed
    /// part never eats a third of a small screen.
    var part: Part = .full

    enum Part { case full, continueOnly, actionsOnly }

    @State private var showFlagPicker = false

    var body: some View {
        switch part {
        case .actionsOnly:
            actions.confirmationDialog("Report this question", isPresented: $showFlagPicker,
                                       titleVisibility: .visible) { flagButtons } message: { flagMessage }
        case .continueOnly, .full:
            fixedFooter
        }
    }

    private var fixedFooter: some View {
        VStack(spacing: 6) {
            if part == .full { actions }
            Button("Continue", action: onContinue)
                .buttonStyle(.chunky(.green))
        }
        .padding(EdgeInsets(top: part == .full ? 4 : 10, leading: LexSpacing.gutter, bottom: 8, trailing: LexSpacing.gutter))
        .frame(maxWidth: .infinity)
        .background(Color.lexBackground)
        .overlay(alignment: .top) { Rectangle().fill(Color.lexLine).frame(height: 1) }
        .confirmationDialog("Report this question", isPresented: $showFlagPicker, titleVisibility: .visible) {
            flagButtons
        } message: {
            flagMessage
        }
    }

    @ViewBuilder private var flagButtons: some View {
        ForEach(FlagReason.allCases, id: \.self) { reason in
            Button(reason.label) { onFlag(reason) }
        }
        Button("Cancel", role: .cancel) {}
    }

    private var flagMessage: some View {
        Text("Your report is saved with this answer when you continue.")
    }

    private var actions: some View {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    disputeButton
                    Spacer(minLength: 0)
                    reportButton
                }
                VStack(alignment: .leading, spacing: 0) {
                    disputeButton
                    reportButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
    }

    /// Only an AI grade can be disputed; a self-grade is already the learner's own call.
    @ViewBuilder private var disputeButton: some View {
        if !isSelfGraded {
            secondary(disputed ? "Grade disputed" : "Dispute grade",
                      icon: disputed ? "checkmark.circle" : "hand.raised",
                      isDone: disputed, action: onDispute)
        }
    }

    private var reportButton: some View {
        secondary(flag.map { "Reported: \($0.label)" } ?? "Report question",
                  icon: flag == nil ? "flag" : "checkmark.circle",
                  isDone: false, action: { showFlagPicker = true })
    }

    private func secondary(_ title: String, icon: String, isDone: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(LexFont.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(isDone ? Color.lexTextSecondary : Color.lexBlueText)
        .disabled(isDone)
    }
}

import SwiftUI
import LexCore

/// C2's anonymisation row: always visible and compact ("Anonymised before saving: names and
/// amounts"), expanding to the switches and the live "what will be stored" diff. Kept outside
/// "Add details" so the controls are never buried (C9).
struct NuggetAnonymiseSection: View {
    @Bindable var model: NuggetFormModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: LexSpacing.md) {
                header
                if model.showAnonymise {
                    divider
                    lockedRow("Replace names", sub: "Your alias list is always applied")
                    divider
                    toggleRow("Amounts to ranges", sub: "S$4.2m \u{2192} S$1\u{2013}5m", isOn: $model.amountsToRanges)
                    divider
                    toggleRow("Dates to month", sub: "12 Sep \u{2192} Sep 2026", isOn: $model.datesToMonths)
                    divider
                    toggleRow("Hide the sector", sub: "\u{2018}bank\u{2019} \u{2192} \u{2018}regulated FS\u{2019}", isOn: $model.hideSector)
                    divider
                    preview
                }
            }
        }
    }

    private var header: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { model.showAnonymise.toggle() }
        } label: {
            Group {
                // Accessibility sizes: "Change" drops under the text instead of breaking words.
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: LexSpacing.sm) {
                        headerText
                        toggleLabel
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .top, spacing: LexSpacing.md) {
                        Image(systemName: "eye.slash")
                            .font(LexFont.label)
                            .foregroundStyle(Color.lexPurpleText)
                            .accessibilityHidden(true)
                        headerText
                        Spacer(minLength: LexSpacing.sm)
                        toggleLabel
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(model.showAnonymise ? "Hides the anonymisation settings" : "Shows the anonymisation settings")
    }

    private var headerText: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Anonymised before saving")
                .font(LexFont.label)
                .foregroundStyle(Color.lexText)
            Text(summary)
                .font(LexFont.metaReading)
                .foregroundStyle(Color.lexTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var toggleLabel: some View {
        HStack(spacing: 4) {
            Text(model.showAnonymise ? "Hide" : "Change")
            Image(systemName: model.showAnonymise ? "chevron.up" : "chevron.down")
                .accessibilityHidden(true)
        }
        .font(LexFont.meta)
        .foregroundStyle(Color.lexBlueText)
        .fixedSize()
    }

    private var summary: String {
        let n = model.previewReplacements.count
        let changes = n == 0 ? "" : " \u{00B7} \(n) change\(n == 1 ? "" : "s") in this note"
        return "Replaces \(model.anonymiseSummary)\(changes)"
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text("What will be stored").font(LexFont.label).foregroundStyle(Color.lexText)
            if model.previewReplacements.isEmpty {
                Text("Nothing to anonymise yet").font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
            } else {
                ForEach(Array(model.previewReplacements.enumerated()), id: \.offset) { _, r in
                    RedactionDiff(original: r.original, placeholder: r.placeholder)
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
    }

    private func lockedRow(_ text: String, sub: String) -> some View {
        HStack {
            rowText(text, sub: sub)
            Spacer()
            Label("Always on", systemImage: "lock.fill")
                .labelStyle(.iconOnly)
                .font(LexFont.meta)
                .foregroundStyle(Color.lexTextTertiary)
        }
        .accessibilityElement(children: .combine)
    }

    private func toggleRow(_ text: String, sub: String, isOn: Binding<Bool>) -> some View {
        HStack {
            rowText(text, sub: sub)
            Spacer()
            SwitchToggle(isOn: isOn).accessibilityLabel(text)
        }
    }

    private func rowText(_ text: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text).font(LexFont.body).foregroundStyle(Color.lexText)
            Text(sub).font(LexFont.metaReading).foregroundStyle(Color.lexTextTertiary)
        }
    }
}

import SwiftUI
import LexCore

/// C2's "Add details" disclosure, collapsed by default. Every field is optional and goes through
/// the same anonymisation pass as the main note before it's stored.
struct NuggetDetailsSection: View {
    @Bindable var model: NuggetFormModel
    let matters: [Matter]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.lg) {
            header
            if model.showDetails {
                matterField
                categoryField
                field("Context", hint: "What was going on (optional)", text: $model.context)
                field("When might this not apply?", hint: "Limits, e.g. \u{201c}only on SG-law SaaS deals\u{201d} (optional)",
                      text: $model.caveats)
                field("Exact wording", hint: "Clause wording that landed (optional)", text: $model.wording)
                field("Source", hint: "Where this came from, e.g. a precedent or a partner\u{2019}s comment (optional)",
                      text: $model.sourceNote)
            }
        }
    }

    private var header: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { model.showDetails.toggle() }
        } label: {
            HStack(spacing: LexSpacing.sm) {
                Image(systemName: model.showDetails ? "minus.circle" : "plus.circle")
                    .accessibilityHidden(true)
                Text(model.showDetails ? "Hide details" : "Add details")
                if !model.showDetails, model.detailCount > 0 {
                    Text("\u{00B7} \(model.detailCount) added")
                        .foregroundStyle(Color.lexTextSecondary)
                }
                Spacer(minLength: 0)
            }
            .font(LexFont.label)
            .foregroundStyle(Color.lexBlueText)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Matter, category, context, limits, wording and source \u{2014} all optional")
    }

    // MARK: - Fields

    private var matterField: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            label("Matter")
            LexFlowLayout {
                chip("None", isOn: model.matterId == nil) { model.matterId = nil }
                ForEach(matters) { matter in
                    chip(matter.codename, isOn: model.matterId == matter.id, icon: "note.text") {
                        model.matterId = matter.id
                    }
                }
            }
        }
    }

    private var categoryField: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            label("Category")
            LexFlowLayout {
                ForEach(NuggetFormModel.categories, id: \.self) { c in
                    chip(c, isOn: model.category == c) { model.category = (model.category == c) ? nil : c }
                }
            }
            TextField("Clause family, e.g. Limitation of liability", text: $model.clauseFamily, axis: .vertical)
                .lexReadingStyle()
                .foregroundStyle(Color.lexText)
                .padding(LexSpacing.md)
                .background(Color.lexSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                        .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                )
                .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
                .accessibilityLabel("Clause family")
        }
    }

    private func field(_ title: String, hint: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            label(title)
            TextAreaAnswer(text: text, placeholder: hint, minHeight: 72)
                .accessibilityLabel(title)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(LexFont.label).foregroundStyle(Color.lexText)
    }

    private func chip(_ text: String, isOn: Bool, icon: String? = nil, action: @escaping () -> Void) -> some View {
        // Selected also shows a tick, so the choice never rests on colour alone.
        Button(action: action) { Pill(text, isOn: isOn, icon: isOn ? "checkmark" : icon) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

import SwiftUI
import LexCore

/// C2 New knowhow (readability pass RD2): one required field, Save always in the top bar, a visible
/// anonymisation row and an optional "Add details" disclosure. Everything is anonymised before it's
/// stored (invariants 3 and 5); the draft stays in memory on `KnowhowHome`, never on disk.
struct NuggetFormView: View {
    /// Room for ~4 lines at any text size, so a typed sentence stays fully visible.
    @ScaledMetric(relativeTo: .body) private var noteMinHeight: CGFloat = 120
    @Bindable var model: NuggetFormModel
    let matters: [Matter]
    /// The home's save path: `model.save`, then close + confirm only on success.
    let onSave: () -> Void
    /// `true` keeps the draft for later, `false` discards it.
    let onClose: (_ keepDraft: Bool) -> Void

    @FocusState private var noteFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    mainField
                    if let error = model.saveError { errorRow(error) }
                    explainer
                    NuggetAnonymiseSection(model: model)
                    NuggetDetailsSection(model: model, matters: matters)
                }
                .padding(LexSpacing.gutter)
                .padding(.bottom, LexSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Color.lexBoard)
        .interactiveDismissDisabled(model.hasText)
        .confirmationDialog("Keep this note?", isPresented: $model.isConfirmingClose, titleVisibility: .visible) {
            Button("Keep draft") { onClose(true) }
            Button("Discard note", role: .destructive) { onClose(false) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A kept draft stays on this device, in memory only, until the app is closed.")
        }
        .task {
            guard model.focusOnAppear else { return }
            try? await Task.sleep(for: .milliseconds(350))   // let the sheet settle before the keyboard rises
            noteFocused = true
        }
        .screenReady("C2")
    }

    // MARK: - Top bar: ✕ · New knowhow · Save (always visible, above the keyboard)

    private var topBar: some View {
        HStack(spacing: LexSpacing.md) {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(LexFont.label)
                    .foregroundStyle(Color.lexText)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")

            Text("New knowhow")
                .font(LexFont.barTitle)
                .foregroundStyle(Color.lexText)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: LexSpacing.sm)

            Button(action: onSave) {
                HStack(spacing: 6) {
                    if model.isSaving { ProgressView().controlSize(.small) }
                    Text(model.isSaving ? "Saving" : "Save")
                }
            }
            .buttonStyle(.chunky(model.canSave ? .green : .disabled, size: .small))
            .fixedSize()
            .disabled(!model.canSave)
            .accessibilityHint(model.canSave ? "" : "Write your note first")
        }
        .padding(.leading, LexSpacing.gutter - 12)   // the ✕ carries its own 44pt hit area
        .padding(.trailing, LexSpacing.gutter)
        .padding(.vertical, LexSpacing.sm)
        .background(Color.lexBoard)
    }

    private func close() {
        if model.hasText {
            model.isConfirmingClose = true
        } else {
            onClose(false)
        }
    }

    // MARK: - Main field

    private var mainField: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text("What do you want to remember?")
                .font(LexFont.label)
                .foregroundStyle(Color.lexText)
            ZStack(alignment: .topLeading) {
                if model.note.isEmpty {
                    Text("One sentence is enough.")
                        .lexReadingStyle()
                        .foregroundStyle(Color.lexTextTertiary)
                        .padding(EdgeInsets(top: 14, leading: 13, bottom: 12, trailing: 12))
                        .accessibilityHidden(true)
                }
                TextEditor(text: $model.note)
                    .lexReadingStyle()
                    .foregroundStyle(Color.lexText)
                    .scrollContentBackground(.hidden)
                    .focused($noteFocused)
                    .padding(8)
                    .frame(minHeight: noteMinHeight)
                    .accessibilityLabel("What do you want to remember?")
            }
            .background(Color.lexSurface)
            .overlay(
                RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                    .strokeBorder(noteFocused ? Color.lexBlue : Color.lexLine, lineWidth: LexBorder.standard)
            )
            .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        }
    }

    private var explainer: some View {
        Label {
            Text("Saved knowhow can come back in your practice as questions, labelled as your own note \u{2014} not legal authority.")
                .font(LexFont.metaReading)
                .foregroundStyle(Color.lexTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "arrow.triangle.2.circlepath")
                .foregroundStyle(Color.lexTextTertiary)
        }
        .font(LexFont.metaReading)
    }

    private func errorRow(_ text: String) -> some View {
        Label {
            Text(text)
                .font(LexFont.reading)
                .foregroundStyle(Color.lexRedText)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.lexRedText)
        }
        .padding(LexSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.lexRedLight)
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI

// L2b — E4's "Edit" sheet. Only plain-text editing happens here: the redaction pass on the
// statement/topic runs in `TriageModel.saveEdit()`, before `TriageView` upserts the concept
// (architecture §8, item 5; invariant 3).
struct ConceptEditSheet: View {
    let model: TriageModel
    let onSave: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    field("Statement") {
                        TextEditor(text: statementBinding)
                            .font(LexFont.body)
                            .foregroundStyle(Color.lexText)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                            .frame(minHeight: 120)
                    }
                    field("Topic") {
                        TextField("Topic", text: topicBinding)
                            .font(LexFont.body)
                            .foregroundStyle(Color.lexText)
                            .padding(10)
                    }
                    Button("Save", action: onSave)
                        .buttonStyle(.chunky(.blue))
                }
                .padding(LexSpacing.gutter)
            }
            .background(Color.lexBoard)
            .navigationTitle("Edit concept")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.cancelEdit() }
                }
            }
        }
    }

    @ViewBuilder
    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text(label).font(LexFont.button.weight(.black)).textCase(nil).foregroundStyle(Color.lexText)
            content()
                .background(Color.lexSurface2)
                .overlay(
                    RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous)
                        .strokeBorder(Color.lexLine, lineWidth: LexBorder.standard)
                )
                .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
        }
    }

    private var statementBinding: Binding<String> {
        Binding(get: { model.editing?.statement ?? "" }, set: { model.editing?.statement = $0 })
    }

    private var topicBinding: Binding<String> {
        Binding(get: { model.editing?.topic ?? "" }, set: { model.editing?.topic = $0 })
    }
}

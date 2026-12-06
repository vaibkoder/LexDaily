import SwiftUI
import LexCore

/// C3 inspect/edit sheet for one practice question made from the user's note: the prompt, model
/// answer, key points and the cited note text. An edit is anonymised like the note, must pass
/// `GroundingWall.check` against the note's source + passage, and only then replaces the question
/// (`questions.add` upserts by id). "Remove from practice" retires it.
struct NuggetQuestionInspectSheet: View {
    let question: Question
    let nugget: Nugget
    var startEditing = false
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppServices.self) private var services

    @State private var current: Question?
    @State private var source: Source?
    @State private var passages: [Passage] = []
    @State private var isEditing = false
    @State private var promptDraft = ""
    @State private var answerDraft = ""
    @State private var problems: [String] = []
    @State private var confirmRemove = false

    private var shown: Question { current ?? question }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit question" : "Practice question")
                    .font(LexFont.barTitle).foregroundStyle(Color.lexText)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(isEditing ? "Cancel" : "Close") { isEditing ? cancelEdit() : dismiss() }
                    .font(LexFont.label).foregroundStyle(Color.lexBlueText)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, LexSpacing.gutter)
            Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
            ScrollView {
                VStack(alignment: .leading, spacing: LexSpacing.lg) {
                    NuggetQuestionFormatBadge(format: shown.format)
                    if isEditing { editor } else { reader }
                    citedNote
                    if !isEditing { actions }
                }
                .padding(LexSpacing.gutter)
            }
        }
        .background(Color.lexBoard)
        .interactiveDismissDisabled(isEditing)
        .confirmationDialog("Remove this question from practice?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove from practice", role: .destructive) { Task { await remove() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It won\u{2019}t come up in your sessions again. Your note stays in Knowhow.")
        }
        .task { await load() }
    }

    // MARK: - Read

    private var reader: some View {
        VStack(alignment: .leading, spacing: LexSpacing.lg) {
            block("Question") { Text(shown.prompt).lexReadingStyle(LexFont.prompt) }
            block("Model answer") { Text(shown.modelAnswer).lexReadingStyle() }
            block("Key points") {
                VStack(alignment: .leading, spacing: LexSpacing.sm) {
                    ForEach(Array(shown.rubric.enumerated()), id: \.offset) { i, point in
                        HStack(alignment: .firstTextBaseline, spacing: LexSpacing.sm) {
                            Text("\(i + 1).").font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                            Text(point.point).lexReadingStyle()
                        }
                    }
                }
            }
        }
        .foregroundStyle(Color.lexText)
    }

    // MARK: - Edit

    private var editor: some View {
        VStack(alignment: .leading, spacing: LexSpacing.lg) {
            block("Question") { TextAreaAnswer(text: $promptDraft, placeholder: "The question") }
            block("Model answer") { TextAreaAnswer(text: $answerDraft, placeholder: "The model answer", minHeight: 140) }
            Text("Edits are anonymised like your note. Before saving, the app checks the question is complete and its quotes still match your note \u{2014} it can\u{2019}t check what you write is right in law. The question stays labelled as your note.")
                .font(LexFont.metaReading).foregroundStyle(Color.lexTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !problems.isEmpty {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Not saved \u{2014} this edit didn\u{2019}t pass the checks:").font(LexFont.label)
                        ForEach(problems, id: \.self) { Text("\u{2022} \($0)").lexReadingStyle() }
                    }
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .foregroundStyle(Color.lexRedText)
                .padding(LexSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.lexRedLight)
                .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
            }
            Button("Check and save edit") { Task { await saveEdit() } }
                .buttonStyle(.chunky(canSaveEdit ? .green : .disabled))
                .disabled(!canSaveEdit)
        }
    }

    private var canSaveEdit: Bool {
        !promptDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !answerDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Cited note + actions

    private var citedNote: some View {
        block("Cited from your note") {
            VStack(alignment: .leading, spacing: LexSpacing.sm) {
                ForEach(shown.citations, id: \.id) { c in
                    Text("\u{201c}\(c.anchor)\u{201d} \u{00B7} \(c.locator)").lexReadingStyle(LexFont.doc)
                }
                Text(passages.first?.text ?? NuggetDisplay.noteText(for: nugget))
                    .lexReadingStyle(LexFont.metaReading)
                    .foregroundStyle(Color.lexTextSecondary)
                    .padding(LexSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.lexSurface2)
                    .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
                Label("Your knowhow \u{2014} personal note, not legal authority", systemImage: "person.crop.circle")
                    .font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: LexSpacing.md) {
            Button("Edit question", action: beginEdit).buttonStyle(.chunky(.ghost))
            Button(role: .destructive) { confirmRemove = true } label: {
                Label("Remove from practice", systemImage: "minus.circle")
                    .font(LexFont.label).foregroundStyle(Color.lexRedText)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private func block<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            Text(title).font(LexFont.label).foregroundStyle(Color.lexText)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func load() async {
        let sourceId = question.citations.first?.source ?? NuggetDisplay.sourceId(for: nugget)
        source = await services.repos.sources.sources().first { $0.id == sourceId }
        passages = await services.repos.sources.passages(sourceId: sourceId)
        if startEditing { beginEdit() }
    }

    private func beginEdit() {
        promptDraft = shown.prompt
        answerDraft = shown.modelAnswer
        problems = []
        isEditing = true
    }

    private func cancelEdit() {
        problems = []
        isEditing = false
    }

    private func saveEdit() async {
        let aliases = await services.repos.matters.aliases()
        func clean(_ s: String) -> String {
            Anonymiser.apply(s.trimmingCharacters(in: .whitespacesAndNewlines), options: nugget.anonymisation,
                             aliases: aliases).redacted.value
        }
        var edited = shown
        edited.prompt = clean(promptDraft)
        edited.modelAnswer = clean(answerDraft)
        guard let source, !passages.isEmpty else {
            problems = ["Your note\u{2019}s text isn\u{2019}t in the library, so the edit can\u{2019}t be checked."]
            return
        }
        let errors = GroundingWall.check(edited, sources: [source.id: source], passages: passages)
        guard errors.isEmpty else {
            problems = errors.map(Self.plainWords)
            NSLog("[Knowhow] edit rejected by the wall for %@: %@", edited.id, errors.joined(separator: "; "))
            return
        }
        await services.repos.questions.add([edited])
        NSLog("[Knowhow] edited question %@ passed the wall", edited.id)
        current = edited
        problems = []
        isEditing = false
        onChanged()
    }

    private func remove() async {
        await services.repos.questions.retire(shown.id, reason: "Removed by user")
        NSLog("[Knowhow] removed question %@ from practice", shown.id)
        onChanged()
        dismiss()
    }

    /// The wall's messages, in plainer words where it helps.
    private static func plainWords(_ error: String) -> String {
        if error.contains("academic") { return "It reads as academic (words like \u{201c}discuss\u{201d} or \u{201c}justify\u{201d}) \u{2014} keep it practical." }
        if error.hasPrefix("model_answer too long") { return error.replacingOccurrences(of: "model_answer", with: "The model answer") }
        if error.hasPrefix("hypothetical prompt too long") { return error.replacingOccurrences(of: "hypothetical prompt", with: "The question") }
        if error == "missing prompt" { return "The question is empty." }
        if error == "missing model_answer" { return "The model answer is empty." }
        return error
    }
}

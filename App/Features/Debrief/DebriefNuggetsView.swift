import SwiftUI
import LexCore

// D4 What you learned — pushed after D3's "Done, find the nuggets". A pushed root: it never wraps its
// own `NavigationStack` (architecture §5.6).
struct DebriefNuggetsView: View {
    @Bindable var model: DebriefNuggetsModel
    let onFinished: () -> Void

    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                TopBar(leading: .back, onLeading: { dismiss() }, progress: nil, title: "What you learned")

                if model.isLoading {
                    Card {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Lex is looking for nuggets…").font(LexFont.body).foregroundStyle(Color.lexTextSecondary)
                        }
                    }
                } else {
                    LexTalkRow(text: summary, pose: .wow)

                    if let error = model.errorMessage {
                        WarnBox(text: error)
                        Button("Try again") { Task { await model.retry(services: services) } }
                            .buttonStyle(.chunky(.ghost, size: .small))
                    }

                    ForEach(model.candidates) { candidate in
                        DebriefCandidateCard(model: model, candidate: candidate)
                    }

                    if !model.toCheck.isEmpty {
                        VStack(alignment: .leading, spacing: LexSpacing.sm) {
                            Text("To check").font(LexFont.heading).foregroundStyle(Color.lexText)
                            ForEach(model.toCheck) { item in
                                WarnBox(text: "\(item.claim) This is on your research list and won't be "
                                        + "quizzed until you confirm it.")
                            }
                        }
                    }

                    HStack {
                        Text("Delete raw transcript after saving").font(LexFont.body).foregroundStyle(Color.lexText)
                        Spacer()
                        SwitchToggle(isOn: Binding(get: { !model.keepTranscript }, set: { model.keepTranscript = !$0 }))
                    }

                    if let saveError = model.saveError {
                        WarnBox(text: saveError)
                    }
                    Button(saveLabel) { Task { await save() } }
                        .buttonStyle(.chunky(model.keptCount > 0 ? .green : .disabled))
                        .disabled(model.keptCount == 0)
                }
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: Binding(get: { model.showAckSheet }, set: { model.showAckSheet = $0 })) {
            AcknowledgementSheet(onDone: {
                model.showAckSheet = false
                Task { await model.retry(services: services) }   // renewed ack: try the extraction again
            })
        }
        .sheet(isPresented: Binding(get: { model.editingId != nil }, set: { if !$0 { model.cancelEdit() } })) {
            DebriefEditNuggetSheet(model: model)
        }
        .task {
            await model.load(services: services)
            ScreenReady.log(["D4"])
        }
    }

    private var summary: String {
        let n = model.candidates.count
        let checks = model.toCheck.count
        var parts: [String] = []
        if n > 0 { parts.append("\(n) nugget\(n == 1 ? "" : "s")") }
        if checks > 0 { parts.append("\(checks) thing\(checks == 1 ? "" : "s") to check") }
        return parts.isEmpty ? "Nothing to save from this one." : "I found \(parts.joined(separator: " and "))."
    }

    private var saveLabel: String { "Save \(model.keptCount) nugget\(model.keptCount == 1 ? "" : "s")" }

    private func save() async {
        if await model.save(services: services) { onFinished() }
    }
}

private struct DebriefCandidateCard: View {
    let model: DebriefNuggetsModel
    let candidate: DebriefNuggetsModel.Candidate

    private var quote: String? { candidate.nugget.quotes.first }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                if let quote, quote != candidate.nugget.whatHappened {
                    QuoteBlock(text: quote)
                }
                Text(candidate.nugget.whatHappened).font(LexFont.body).foregroundStyle(Color.lexText)
                if !candidate.nugget.whatWorked.isEmpty {
                    Text(candidate.nugget.whatWorked).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)
                }
                if !candidate.kept {
                    Badge("Dropped", tint: .lexTextSecondary, tintLight: .lexSurface2)
                }
                HStack(spacing: 8) {
                    Button("Edit") { model.beginEdit(candidate.id) }.buttonStyle(.chunky(.ghost, size: .small))
                    if candidate.kept {
                        Button("Drop") { model.drop(candidate.id) }.buttonStyle(.chunky(.red, size: .small))
                    } else {
                        Button("Keep") { model.keep(candidate.id) }.buttonStyle(.chunky(.green, size: .small))
                    }
                }
            }
        }
    }
}

private struct DebriefEditNuggetSheet: View {
    @Bindable var model: DebriefNuggetsModel
    @Environment(AppServices.self) private var services

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: LexSpacing.md) {
                TextAreaAnswer(text: $model.editingText, placeholder: "What happened…")
                Button("Save") { Task { await model.commitEdit(services: services) } }
                    .buttonStyle(.chunky(.blue))
                Spacer()
            }
            .padding(LexSpacing.gutter)
            .navigationTitle("Edit nugget")
        }
    }
}

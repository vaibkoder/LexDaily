import SwiftUI
import LexCore

// E2 Tag a source (screens.md, README invariant 2): required metadata before extraction. Runs after
// E3, per the master decision (redact first, tag second).
struct TagSourceView: View {
    @Bindable var model: LibraryImportModel
    let onSaved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var choosingAsAt = false
    @State private var draftAsAt = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                TopBar(leading: .back, onLeading: { dismiss() }, progress: nil, title: "New source")

                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Badge(model.type.libraryTag, tint: .lexTextSecondary, tintLight: .lexSurface2)
                            Spacer()
                        }
                        Text(model.fileName ?? "Pasted text").font(LexFont.body).foregroundStyle(Color.lexText)
                        Text(model.previewSubtitle).font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: LexSpacing.md) {
                        fieldRow("Title") {
                            TextField("Title", text: $model.title)
                                .font(LexFont.body).multilineTextAlignment(.trailing)
                        }
                        divider
                        fieldRow("Short name") {
                            TextField("Short name", text: $model.shortName)
                                .font(LexFont.body).multilineTextAlignment(.trailing)
                        }
                        divider
                        fieldRow("Type") {
                            Menu {
                                ForEach(SourceType.allCases, id: \.self) { t in
                                    Button(t.libraryLabel) { model.type = t }
                                }
                            } label: {
                                Label(model.type.libraryLabel, systemImage: "chevron.up.chevron.down")
                                    .font(LexFont.body).foregroundStyle(Color.lexBlueText)
                            }
                        }
                        divider
                        fieldRow("Jurisdiction") {
                            TextField("SG", text: $model.jurisdiction)
                                .font(LexFont.body).multilineTextAlignment(.trailing)
                        }
                        divider
                        asAtRow
                        divider
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Domain").font(LexFont.button.weight(.black)).textCase(nil)
                                .foregroundStyle(Color.lexText)
                            LibraryFlowLayout {
                                ForEach(Taxonomy.areas, id: \.key) { area in
                                    Button { toggleDomain(area.name) } label: {
                                        Pill(area.name, isOn: model.domains.contains(area.name))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        divider
                        fieldRow("Licence") {
                            TextField("e.g. Own copy · study", text: $model.licenceNote)
                                .font(LexFont.body).multilineTextAlignment(.trailing)
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("From an executed client document?").font(LexFont.body).foregroundStyle(Color.lexText)
                            Spacer()
                            SwitchToggle(isOn: $model.clientDerived)
                        }
                        if model.clientDerived {
                            ClientDocBlockedNotice()
                        }
                    }
                }

                if model.firmPolicyRequired {
                    CheckboxRow(text: "Firm policy allows me to use this",
                               isChecked: $model.firmPolicyAcknowledged)
                }

                if model.isOld, !model.clientDerived {
                    WarnBox(text: "This source is \(model.ageYears) years old. Questions from it will say "
                            + "\u{201c}check currency\u{201d}.")
                }

                Button("Extract concepts") { save() }
                    .buttonStyle(.chunky(model.canSave ? .blue : .disabled))
                    .disabled(!model.canSave)
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .screenReady("E2")
    }

    /// Invariant 2: as-at starts unset; the user must pick it (no silent default of today).
    @ViewBuilder
    private var asAtRow: some View {
        if model.asAt != nil {
            fieldRow("As at") {
                DatePicker("", selection: Binding(get: { model.asAt ?? draftAsAt }, set: { model.asAt = $0 }),
                           displayedComponents: .date)
                    .labelsHidden()
            }
        } else if choosingAsAt {
            VStack(alignment: .leading, spacing: 8) {
                Text("As at").font(LexFont.button.weight(.black)).textCase(nil).foregroundStyle(Color.lexText)
                DatePicker("", selection: $draftAsAt, displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden()
                Button("Use this date") { model.asAt = draftAsAt; choosingAsAt = false }
                    .buttonStyle(.chunky(.ghost, size: .small))
            }
        } else {
            fieldRow("As at") {
                Button("Choose date (required)") {
                    draftAsAt = services.clock.now
                    choosingAsAt = true
                }
                .font(LexFont.body).foregroundStyle(Color.lexRedText)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
    }

    @ViewBuilder
    private func fieldRow<Trailing: View>(_ label: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack {
            Text(label).font(LexFont.button.weight(.black)).textCase(nil).foregroundStyle(Color.lexText)
            Spacer()
            trailing()
        }
    }

    private func toggleDomain(_ name: String) {
        if model.domains.contains(name) { model.domains.remove(name) } else { model.domains.insert(name) }
    }

    @Environment(AppServices.self) private var services

    private func save() {
        Task {
            guard let source = model.makeSource(now: services.clock.now) else { return }
            let passages = model.finalPassages()
            await services.repos.sources.add(source, passages: passages)
            onSaved(source.id)
        }
    }
}

private struct ClientDocBlockedNotice: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "hand.raised.fill").font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.lexRedText)
            Text("LexDaily is never itself a source of law, and never keeps a client's own document. "
                + "Save is disabled — try a precedent or your own notes instead.")
                .font(LexFont.meta).foregroundStyle(Color.lexRedText)
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .background(Color.lexRedLight)
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
    }
}

/// A minimal left-to-right wrapping layout for the domain `Pill`s (no design-system flow layout exists yet).
private struct LibraryFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

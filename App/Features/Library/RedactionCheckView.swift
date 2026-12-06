import SwiftUI
import LexCore

// E3 Redaction check (screens.md, README invariant 3): on-device review of every auto-redacted
// identifier, before anything is stored or sent to the AI. Always runs, for every import.
struct RedactionCheckView: View {
    let model: LibraryImportModel
    let onContinue: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                TopBar(leading: .back, onLeading: { dismiss() }, progress: nil, title: "Check redactions")
                Text(subtitle).font(LexFont.meta).foregroundStyle(Color.lexTextSecondary)

                if model.replacements.isEmpty {
                    Card { Text("Nothing to redact").font(LexFont.body).foregroundStyle(Color.lexTextSecondary) }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: LexSpacing.md) {
                            ForEach(Array(model.replacements.enumerated()), id: \.offset) { _, replacement in
                                RedactionCheckRow(model: model, replacement: replacement)
                                if replacement != model.replacements.last {
                                    Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                                }
                            }
                        }
                    }
                }

                if let pending = model.pendingHighRisk {
                    HighRiskConfirmBox(replacement: pending, onConfirm: model.confirmKeepOriginal,
                                      onCancel: model.cancelKeepOriginal)
                }

                Card {
                    HStack(spacing: LexSpacing.sm) {
                        TextField("Add a term to redact", text: Binding(get: { model.newTermText },
                                                                        set: { model.newTermText = $0 }))
                            .font(LexFont.body)
                        Button("Add") { model.addTerm() }
                            .buttonStyle(.chunky(.ghost, size: .small))
                            .disabled(model.newTermText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lock.fill").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.lexTextTertiary)
                    Text("This runs on your phone. The original is never uploaded.")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }

                Button("Looks right", action: onContinue)
                    .buttonStyle(.chunky(.blue))
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .screenReady("E3")
    }

    private var subtitle: String {
        let name = model.fileName ?? "Pasted text"
        let n = model.replacements.count
        return "\(name) · \(n) change\(n == 1 ? "" : "s")"
    }
}

private struct RedactionCheckRow: View {
    let model: LibraryImportModel
    let replacement: Replacement

    private var isKept: Bool { model.isKeptOriginal(replacement) }

    var body: some View {
        HStack(alignment: .top, spacing: LexSpacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                RedactionDiff(original: replacement.original, placeholder: replacement.placeholder)
                if replacement.kind.isHighRisk {
                    Text("high risk").font(LexFont.eyebrow).lexEyebrowStyle().foregroundStyle(Color.lexRedText)
                }
            }
            Spacer(minLength: 8)
            if replacement.kind == .alias {
                AliasLockedBadge()   // invariant 5: no toggle, the alias list always applies
            } else {
                VStack(spacing: 2) {
                    SwitchToggle(isOn: Binding(get: { !isKept }, set: { redacted in
                        if redacted { model.reRedact(replacement) } else { model.requestKeepOriginal(replacement) }
                    }))
                    Text(isKept ? "Original" : "Redact").font(LexFont.eyebrow).foregroundStyle(Color.lexTextTertiary)
                }
            }
        }
    }
}

private struct AliasLockedBadge: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Image(systemName: "lock.fill").font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.lexTextSecondary)
            Text("Alias list — always applied").font(LexFont.eyebrow).foregroundStyle(Color.lexTextTertiary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 96, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HighRiskConfirmBox: View {
    let replacement: Replacement
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LexSpacing.sm) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(Color.lexRedText)
                Text("Keep \"\(replacement.original)\" as written? This looks like \(kindArticle) \(kindLabel), "
                    + "which is usually best kept redacted.")
                    .font(LexFont.meta).foregroundStyle(Color.lexRedText)
            }
            HStack(spacing: LexSpacing.sm) {
                Button("Cancel", action: onCancel).buttonStyle(.chunky(.ghost, size: .small))
                Button("Yes, keep original", action: onConfirm).buttonStyle(.chunky(.red, size: .small))
            }
        }
        .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        .background(Color.lexRedLight)
        .clipShape(RoundedRectangle(cornerRadius: LexRadius.md, style: .continuous))
    }

    private var kindLabel: String {
        switch replacement.kind {
        case .nric: "NRIC/FIN"
        case .uen: "UEN"
        case .email: "email address"
        case .phone: "phone number"
        default: "sensitive value"
        }
    }

    /// "an NRIC/FIN" / "a UEN" / "an email address" / "a phone number" / "a sensitive value".
    private var kindArticle: String {
        ["a", "e", "i", "o", "u"].contains(kindLabel.first.map { Character($0.lowercased()) } ?? " ") ? "an" : "a"
    }
}

import SwiftUI
import LexCore

// D2:aliases — the on-device-only alias editor (00-master.md "Prototype gaps: decisions": the
// prototype's D2 shows this row locked, "not modeled as its own screen"). Real names never leave this
// screen: they're never sent to the AI, backed up, or shown anywhere else (README invariant 5).
// A pushed root: it never wraps its own `NavigationStack` (architecture §5.6).
struct AliasListView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    @State private var aliases: [AliasEntry] = []
    @State private var newRealName = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LexSpacing.lg) {
                TopBar(leading: .back, onLeading: { dismiss() }, progress: nil, title: "Alias list")

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lock.fill").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.lexTextTertiary)
                    Text("Stays on this iPhone. Never sent to the AI or included in backups.")
                        .font(LexFont.meta).foregroundStyle(Color.lexTextTertiary)
                }

                if loaded, aliases.isEmpty {
                    Card { Text("No aliases yet.").font(LexFont.body).foregroundStyle(Color.lexTextSecondary) }
                } else {
                    Card {
                        VStack(alignment: .leading, spacing: LexSpacing.md) {
                            ForEach(Array(aliases.enumerated()), id: \.offset) { index, _ in
                                AliasRow(alias: binding(for: index), error: rowError(index),
                                         onDelete: { remove(index) })
                                if index < aliases.count - 1 {
                                    Rectangle().fill(Color.lexLine).frame(height: LexBorder.standard)
                                }
                            }
                        }
                    }
                }

                if hasErrors {
                    WarnBox(text: "Each real name needs its own placeholder. Fix the highlighted row"
                            + (errorIndices.count == 1 ? "" : "s") + " — changes aren't saved until then.")
                }

                Card {
                    HStack(spacing: LexSpacing.sm) {
                        TextField("Add a real name", text: $newRealName).font(LexFont.body)
                        Button("Add", action: addAlias)
                            .buttonStyle(.chunky(.ghost, size: .small))
                            .disabled(newRealName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .padding(LexSpacing.gutter)
        }
        .background(Color.lexBoard)
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .onChange(of: aliases) { _, _ in Task { await save() } }
        .screenReady("D2")
    }

    private func binding(for index: Int) -> Binding<AliasEntry> {
        Binding(get: { aliases[index] }, set: { aliases[index] = $0 })
    }

    private func load() async {
        aliases = await services.repos.matters.aliases()
        loaded = true
    }

    private func addAlias() {
        let name = newRealName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let placeholder = AliasSuggestion.next(existing: aliases)
        aliases.append(AliasEntry(realName: name, placeholder: placeholder))
        newRealName = ""
    }

    private func remove(_ index: Int) {
        aliases.remove(at: index)
    }

    // MARK: - Validation: placeholders must be unique and non-empty (00-master.md)

    private static func key(_ placeholder: String) -> String {
        placeholder.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// Rows whose placeholder is empty or shared with another row. Nothing is dropped silently.
    private var errorIndices: Set<Int> {
        var counts: [String: Int] = [:]
        for a in aliases { counts[Self.key(a.placeholder), default: 0] += 1 }
        return Set(aliases.indices.filter { i in
            let k = Self.key(aliases[i].placeholder)
            return k.isEmpty || (counts[k] ?? 0) > 1
        })
    }

    private var hasErrors: Bool { !errorIndices.isEmpty }

    private func rowError(_ index: Int) -> String? {
        guard errorIndices.contains(index) else { return nil }
        return Self.key(aliases[index].placeholder).isEmpty ? "Needs a placeholder" : "Placeholder already used"
    }

    private func save() async {
        guard loaded, !hasErrors else { return }   // blocked until every placeholder is unique
        await services.repos.matters.setAliases(aliases)
    }
}

private struct AliasRow: View {
    @Binding var alias: AliasEntry
    let error: String?
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            row
            if let error {
                Text(error).font(LexFont.meta).foregroundStyle(Color.lexRedText)
            }
        }
    }

    private var row: some View {
        HStack(spacing: LexSpacing.sm) {
            Text(alias.realName).font(LexFont.body).foregroundStyle(Color.lexText)
            Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.lexTextTertiary)
                .accessibilityLabel("becomes")
            TextField("[CLIENT A]", text: $alias.placeholder)
                .font(LexFont.meta).foregroundStyle(Color.lexPurpleText).multilineTextAlignment(.trailing)
            Button(action: onDelete) {
                Image(systemName: "trash").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.lexRedText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove alias")
        }
    }
}

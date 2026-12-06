import SwiftUI
import LexCore

// A1 Welcome (screens.md). No progress bar, no tab bar. Two exits: "Get started" (into the
// flow) and "Restore from a backup" (there are no accounts, so this replaces "I already have
// an account").
struct OnboardingWelcomeView: View {
    var onGetStarted: () -> Void
    var onFinish: () -> Void

    @Environment(AppServices.self) private var services
    @State private var isImporting = false
    @State private var restoreError: String?
    @State private var isRestoring = false

    var body: some View {
        // Large text: the whole welcome scrolls rather than truncating its copy and buttons.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): restore(from: url)
            case .failure(let error): restoreError = error.localizedDescription
            }
        }
        .screenReady("A1")
    }

    private var content: some View {
        VStack(spacing: LexSpacing.xl) {
            Spacer(minLength: 0)
            LexMascot(pose: .wow, size: 140)
            VStack(spacing: 10) {
                Text("Keep your law fresh.")
                    .font(LexFont.hero)
                    .foregroundStyle(Color.lexText)
                    .multilineTextAlignment(.center)
                Text("Fifteen minutes a day across everything you know, built from your own materials.")
                    .font(LexFont.body)
                    .foregroundStyle(Color.lexTextSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, LexSpacing.xl)
            if let restoreError {
                Text(restoreError)
                    .font(LexFont.meta)
                    .foregroundStyle(Color.lexRedText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LexSpacing.xl)
            }
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Button("Get started", action: onGetStarted).buttonStyle(.chunky(.green))
                Button("Restore from a backup") { isImporting = true }
                    .buttonStyle(.chunky(isRestoring ? .disabled : .ghost))
                    .disabled(isRestoring)
            }
            .padding(.horizontal, LexSpacing.gutter)
        }
        .padding(.vertical, LexSpacing.xl)
    }

    private func restore(from url: URL) {
        isRestoring = true
        Task {
            do {
                try await BackupIO.restore(from: url, into: services.repos)
                onFinish()
            } catch {
                restoreError = "Couldn't restore that backup."
                isRestoring = false
                NSLog("[Onboarding] restore failed: %@", String(describing: error))
            }
        }
    }
}

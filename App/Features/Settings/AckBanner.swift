import SwiftUI

// S1: a gold WarnBox when the ack is missing, lapsed or within 3 days of lapsing
// → Renew; empty when valid. Shown on Learn (B1, S2) and in Settings.
struct AckBanner: View {
    @Environment(AppServices.self) private var services
    @State private var status: AcknowledgementStatus = .valid(daysLeft: 30)
    @State private var loaded = false
    @State private var showRenew = false

    var body: some View {
        Group {
            if loaded, status.needsWarning {
                VStack(alignment: .leading, spacing: 8) {
                    WarnBox(text: status.message)
                    Button("Renew", action: { showRenew = true })
                        .buttonStyle(.chunky(.blue, size: .small))
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showRenew) {
            AcknowledgementSheet(onDone: {
                showRenew = false
                Task { await load() }
            })
        }
    }

    private func load() async {
        // `-screen SET:ackLapsed`: this is a display-only override for the screenshot — there's
        // no repository call to force a real acknowledgement into the past.
        if LaunchArgs.screen?.tag == "SET:ackLapsed" {
            status = .lapsed(daysAgo: 5)
        } else {
            let ack = await services.repos.settings.currentAck()
            status = AcknowledgementStatus.compute(ack: ack, now: services.clock.now)
        }
        loaded = true
    }
}

import SwiftUI
import LexCore

// Architecture §6 and §14.

struct RootView: View {
    @Environment(AppServices.self) private var services
    @State private var onboarded: Bool?            // nil until loaded after bootstrap
    @State private var forceOnboarding = false     // `-screen A…` shows onboarding even when onboarded

    var body: some View {
        content
            .task(id: services.ready) { await start() }
            .onChange(of: services.route) { _, route in consume(route) }
    }

    @ViewBuilder private var content: some View {
        if !services.ready || onboarded == nil {
            RootSplashView()
        } else if LaunchArgs.gallery {
            DesignGallery()
        } else if let screen = LaunchArgs.screen, LaunchArgs.target(for: screen) == .hosted {
            ScreenHost(screen: screen)
        } else if onboarded == false || forceOnboarding {
            OnboardingFlow(onFinish: finishOnboarding)
        } else {
            RootTabContainer()
        }
    }

    private func start() async {
        guard services.ready, onboarded == nil else { return }
        let settings = await services.repos.settings.settings()
        if let tab = LaunchArgs.tab { services.tab = tab }
        if let screen = LaunchArgs.screen {
            switch LaunchArgs.target(for: screen) {
            case .onboarding: forceOnboarding = true
            case let .tab(tab, route):
                services.tab = tab
                services.route = route
            case .hosted: break
            }
        }
        onboarded = settings.onboarded
        await ReminderScheduling.sync(services)
        await DebriefScheduling.rearmQuietNudges(services)
    }

    /// Switches to the tab that owns the route. The tab root pushes and clears it; `.learn` and `.knowhow`
    /// have nothing to push, so they're cleared here.
    private func consume(_ route: AppRoute?) {
        guard let route else { return }
        switch route {
        case .learn:
            services.tab = .learn
            services.route = nil
        case .knowhow:
            services.tab = .knowhow
            services.route = nil
        case .debrief:
            services.tab = .debrief
        case .library, .settings:
            services.tab = .me
        }
    }

    private func finishOnboarding() {
        Task {
            await services.repos.settings.update { $0.onboarded = true }
            forceOnboarding = false
            onboarded = true
            NSLog("[App] onboarding finished")
        }
    }
}

/// The five tab roots (each owns one NavigationStack) above LexTabBar, bound to `services.tab`.
private struct RootTabContainer: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        @Bindable var services = services
        VStack(spacing: 0) {
            TabView(selection: $services.tab) {
                LearnHome().tag(LexTab.learn).toolbar(.hidden, for: .tabBar)
                KnowhowHome().tag(LexTab.knowhow).toolbar(.hidden, for: .tabBar)
                DebriefHome().tag(LexTab.debrief).toolbar(.hidden, for: .tabBar)
                QuestsHome().tag(LexTab.quests).toolbar(.hidden, for: .tabBar)
                MeHome().tag(LexTab.me).toolbar(.hidden, for: .tabBar)
            }
            LexTabBar(selection: $services.tab)
        }
        .onAppear { NSLog("[Screen] ready shell tab=%@", services.tab.rawValue) }
    }
}

private struct RootSplashView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("LexDaily").font(.largeTitle.bold())
            ProgressView()
        }
    }
}

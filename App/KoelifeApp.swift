import AgentKit
import Core
import DesignSystem
import FeatureCoach
import FeatureFutures
import FeatureReset
import LifeKit
import Persistence
import SwiftUI
import UIKit
import UserNotifications
import VoiceInput

/// Composition root: the only place that wires concrete implementations together.
@main
struct KoelifeApp: App {
    /// Claude for Your Path: the proxy when it's set up, else the key in Secrets.local.xcconfig (ADR 0003).
    private static func claudePaths() -> (any RemotePathMapping)? {
        let info = Bundle.main.infoDictionary
        if let proxy = ClaudeProxyPathMapper.fromBundle(info) {
            return proxy
        }
        return AnthropicDirectPathMapper.fromBundle(info)
    }

    /// Koe's writer and server (ADR 0004): the Vercel server when set up, else the direct key for
    /// Claude's wording; the on-device model otherwise.
    @MainActor
    private static func koeServices() -> KoeServices {
        let info = Bundle.main.infoDictionary
        let server = KoeServerClient.fromBundle(info)
        let remote: (any KoeRemoteWriting)? = server ?? AnthropicDirectKoeWriter.fromBundle(info)
        let environment = (info?["KoelifeApsEnvironment"] as? String).flatMap { $0.hasPrefix("$(") || $0.isEmpty ? nil : $0 }
        return KoeServices(
            writer: KoeWriter(onDevice: FoundationModelsProvider(), remote: remote), cloud: server,
            // The entitlement says "development"; APNs calls that endpoint "sandbox".
            pushEnvironment: environment == "development" ? "sandbox" : environment ?? "production"
        )
    }

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: LifeStore
    @State private var dictation: Dictation
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let store: LifeStore
        if arguments.contains("-ui-testing") {
            #if DEBUG
                store = StateSeeder.store(for: StateSeeder.requestedState(in: arguments))
            #else
                store = LifeStore.preview()
            #endif
        } else {
            let scheduler = UserNotificationScheduler()
            // defaultURL() only throws if Application Support can't be created; the same path
            // without creating it is the best fallback (the first save creates the folder).
            let url = (try? FileLifeRepository.defaultURL())
                ?? URL.applicationSupportDirectory.appending(path: "Koelife/life.json")
            store = LifeStore(
                repository: FileLifeRepository(url: url),
                clock: SystemClock(),
                notifications: scheduler,
                model: FoundationModelsProvider(),
                // Claude with web search through our proxy, when Secrets.xcconfig sets it up (ADR 0003).
                remotePaths: Self.claudePaths(),
                agent: Self.koeServices()
            )
        }
        _store = State(initialValue: store)
        AppDelegate.launchStore = store
        // UI tests and the simulator speak a fixed script; a real device uses on-device transcription.
        let engine: any SpeechEngine = arguments
            .contains("-ui-testing") ? ScriptedSpeechEngine(wordDelay: .milliseconds(30)) : AppleSpeechEngine()
        _dictation = State(initialValue: Dictation(engine: engine))
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .environment(\.dictation, dictation)
                // While the app is open, catch check-in times as they pass (notifications may be off).
                .task(id: scenePhase == .active) {
                    guard scenePhase == .active else { return }
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(30))
                        if store.loadState == .ready {
                            store.refresh(.tick)
                        }
                    }
                }
                .task {
                    appDelegate.store = store
                    if store.loadState == .loading {
                        await store.load()
                    }
                    // Koe's server can push only once iOS hands over a token.
                    if store.agent.cloudStatus != .off {
                        UIApplication.shared.registerForRemoteNotifications()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.refresh(.opened)
            case .background:
                Heartbeat.scheduleNext()
                Task { await store.flush() }
            default: break
            }
        }
    }
}

struct RootView: View {
    let store: LifeStore
    @State private var tab = Tab.initial

    enum Tab: Hashable {
        case path, coach, futures

        /// Koe opens first. Debug builds take `-tab path|koe|futures`, so screenshot evals can open
        /// any tab on any simulator without tapping.
        static var initial: Self {
            #if DEBUG
                let arguments = ProcessInfo.processInfo.arguments
                if let index = arguments.firstIndex(of: "-tab"), index + 1 < arguments.count {
                    switch arguments[index + 1] {
                    case "path": return .path
                    case "futures": return .futures
                    default: return .coach
                    }
                }
            #endif
            return .coach
        }
    }

    var body: some View {
        switch store.loadState {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.Colors.ground)
        case let .failed(message):
            ContentUnavailableView {
                Label("Couldn't open Koelife", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try again") { Task { await store.load() } }
            }
        case .ready:
            if store.state.hasStarted {
                // Path (your days and progress), Koe (the conversation), Two Futures (what you're
                // working toward). Koe opens first.
                TabView(selection: $tab) {
                    SwiftUI.Tab("Path", systemImage: "point.topleft.down.to.point.bottomright.curvepath", value: .path) {
                        PathScreen(store: store).withPillTabBar($tab)
                    }
                    SwiftUI.Tab("Koe", systemImage: "bubble.left.and.bubble.right", value: .coach) {
                        CoachView(store: store, openPath: { tab = .path }).withPillTabBar($tab)
                    }
                    SwiftUI.Tab("Two Futures", systemImage: "star", value: .futures) {
                        TwoFuturesView(store: store).withPillTabBar($tab)
                    }
                }
                .tint(Theme.Colors.accent)
                // The full 1-day reset, opened from the coach after the jump ("go deeper").
                .fullScreenCover(isPresented: Bindable(store).isDeepResetOpen) {
                    ResetView(store: store)
                        .overlay(alignment: .topTrailing) {
                            Button("Later") { store.isDeepResetOpen = false }
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, Theme.Spacing.xl)
                                .padding(.top, Theme.Spacing.s)
                                .accessibilityIdentifier("reset.later")
                        }
                }
                // "What your AI knows": redo or forget the ChatGPT/Claude import (spec 0004).
                .sheet(isPresented: Bindable(store).isAboutYouOpen) {
                    AboutYouSheet(store: store)
                }
            } else {
                ResetView(store: store)
            }
        }
    }
}

private extension View {
    /// Our own text-only pill in place of the system tab bar, as in the design.
    func withPillTabBar(_ selection: Binding<RootView.Tab>) -> some View {
        modifier(PillTabBarHost(selection: selection))
    }
}

/// Stacks the pill under a tab's screen. A `safeAreaInset` here doesn't reach into a screen's own
/// `NavigationStack`, so Koe's composer ended up under the pill; a VStack gives the screen only the
/// space above it. The pill hides while the keyboard is up so it never floats over the composer.
private struct PillTabBarHost: ViewModifier {
    @Binding var selection: RootView.Tab
    @State private var keyboardShown = false

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content
            if !keyboardShown {
                PillTabBar(selection: $selection)
            }
        }
        .background(Theme.Colors.ground)
        .toolbarVisibility(.hidden, for: .tabBar)
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillShowNotification) {
                keyboardShown = true
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                keyboardShown = false
            }
        }
    }
}

/// Three icons in a floating pill; the current one in solid ink. Replaces the system tab bar.
/// Names stay for VoiceOver and the large content viewer (long press).
private struct PillTabBar: View {
    @Binding var selection: RootView.Tab

    private struct Item {
        let tab: RootView.Tab
        let title: LocalizedStringKey
        let icon: String
        let id: String
    }

    private let items = [
        Item(tab: .path, title: "Path", icon: "point.bottomleft.forward.to.point.topright.scurvepath", id: "tab.path"),
        Item(tab: .coach, title: "Koe", icon: "bubble.left", id: "tab.koe"),
        Item(tab: .futures, title: "Two Futures", icon: "arrow.triangle.branch", id: "tab.futures"),
    ]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.id) { item in
                let isSelected = item.tab == selection
                Button { selection = item.tab } label: {
                    Label(item.title, systemImage: item.icon)
                        .labelStyle(.iconOnly)
                        .symbolVariant(isSelected ? .fill : .none)
                        .font(.body.weight(.semibold))
                        // Padding around the icon, so the selected capsule grows with it at large text sizes
                        // instead of the icon spilling past it.
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(minWidth: 60, minHeight: 44)
                        .foregroundStyle(isSelected ? Theme.Colors.onSelection : Theme.Colors.accent.opacity(0.65))
                        .background(isSelected ? Theme.Colors.selection : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
                .accessibilityIdentifier(item.id)
                .accessibilityShowsLargeContentViewer {
                    Label(item.title, systemImage: item.icon)
                }
            }
        }
        .padding(4)
        // Icons only, so the pill stays small at every text size; a long press shows the name.
        .background(Theme.Colors.card, in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.Colors.separator, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.05), radius: 4, y: 1)
        .padding(.bottom, Theme.Spacing.xs)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

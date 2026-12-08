import AgentKit
import Core
import DesignSystem
import FeatureCoach
import FeatureFutures
import FeatureReset
import LifeKit
import Persistence
import SwiftUI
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
                remotePaths: Self.claudePaths()
            )
        }
        _store = State(initialValue: store)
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
                            store.refresh()
                        }
                    }
                }
                .task {
                    appDelegate.store = store
                    if store.loadState == .loading {
                        await store.load()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.refresh()
            case .background: Task { await store.flush() }
            default: break
            }
        }
    }
}

struct RootView: View {
    let store: LifeStore
    @State private var tab: Tab = .coach

    enum Tab: Hashable { case coach, futures }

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
                TabView(selection: $tab) {
                    SwiftUI.Tab("Koe", systemImage: "bubble.left.and.bubble.right", value: .coach) {
                        CoachView(store: store, openFutures: { tab = .futures })
                    }
                    SwiftUI.Tab("Two Futures", systemImage: "star", value: .futures) {
                        FuturesView(store: store)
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

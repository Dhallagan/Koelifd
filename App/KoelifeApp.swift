import AgentKit
import Core
import FeatureCoach
import FeatureFutures
import FeatureReset
import LifeKit
import Persistence
import SwiftUI
import UserNotifications

/// Composition root: the only place that wires concrete implementations together.
@main
struct KoelifeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: LifeStore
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
            store = LifeStore(
                repository: FileLifeRepository(url: FileLifeRepository.defaultURL()),
                clock: SystemClock(),
                notifications: scheduler,
                model: FoundationModelsProvider()
            )
        }
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .task {
                    appDelegate.store = store
                    if store.loadState == .loading { await store.load() }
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
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black)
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
                    SwiftUI.Tab("Koe", systemImage: "bubble.left.and.text.bubble.right", value: .coach) {
                        CoachView(store: store, openFutures: { tab = .futures })
                    }
                    SwiftUI.Tab("Two Futures", systemImage: "circle.lefthalf.filled", value: .futures) {
                        FuturesView(store: store)
                    }
                }
                .tint(Color(red: 0.91, green: 0.761, blue: 0.478))
            } else {
                ResetView(store: store)
            }
        }
    }
}

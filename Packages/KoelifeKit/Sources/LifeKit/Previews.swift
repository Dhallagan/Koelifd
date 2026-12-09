import AgentKit
import Core
import Foundation

/// An in-memory repository for previews and UI tests (no disk, no SwiftData).
public actor MemoryRepository: LifeRepository {
    private var stored: LifeState
    public init(_ state: LifeState = LifeState()) {
        stored = state
    }

    public func load() async throws -> LifeState {
        stored
    }

    public func save(_ state: LifeState) async throws {
        stored = state
    }
}

public extension LifeStore {
    /// A store already loaded with sample content, for `#Preview` and seeded states.
    /// `phase` nil gives the active coach after a finished reset.
    static func preview(_ phase: ResetPhase? = nil, aiAvailable: Bool = true, now: Date = .now) -> LifeStore {
        seeded(Samples.state(phase, now: now), aiAvailable: aiAvailable, now: now)
    }

    /// A store loaded with exactly `state`, for seeded UI-test states.
    /// `usesClaude` stands in a scripted Claude proxy for Your Path, as when Secrets.xcconfig is set.
    static func seeded(_ state: LifeState, aiAvailable: Bool = true, usesClaude: Bool = false, now: Date = .now) -> LifeStore {
        var state = state
        // Seeded states keep Koe's own messages out of the way (UI tests count thread messages),
        // unless the state sets the agent up itself.
        if state.agentState == nil {
            state.koe.policy.paused = true
        }
        let model: any LanguageModelProvider = ScriptedLanguageModel(
            keyed: ["JUMP:": Samples.pathReply, "IDENTITY:": Samples.planReply],
            // The sample path is about angel investing; any other goal gets the template to fill in.
            keyedOnlyFor: ["JUMP:": ["WANTS TO BE: angel", "WANTS TO BE: an angel", "WANTS TO BE: investor", "WANTS TO BE: an investor"]],
            available: aiAvailable
        )
        let store = LifeStore(
            repository: MemoryRepository(state), clock: FixedClock(now),
            notifications: NoNotifications(), model: model,
            remotePaths: usesClaude ? ScriptedRemotePathMapper(reply: Samples.pathReply) : nil,
            initialState: state
        )
        store.markReady(aiAvailable: aiAvailable, pathAIAvailable: aiAvailable || usesClaude)
        return store
    }
}

import Core
import Foundation

/// The only way features talk to a language model. Concrete SDKs stay behind this protocol.
public protocol LanguageModelProvider: Sendable {
    /// Whether the model can be used right now (device support, settings, model downloaded).
    func isAvailable() async -> Bool
    /// Single-turn completion. `instructions` are ours; `prompt` may contain user text and is treated as content.
    func complete(instructions: String, prompt: String) async throws -> String
}

public enum AgentError: Error, Equatable {
    case unavailable
    case timedOut
    case unreadableResponse
}

/// Runs `operation`, failing with `AgentError.timedOut` after `seconds`.
public func withTimeout<T: Sendable>(
    seconds: Double,
    _ operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            throw AgentError.timedOut
        }
        guard let result = try await group.next() else { throw AgentError.timedOut }
        group.cancelAll()
        return result
    }
}

/// Fake model for tests, previews and `-ui-testing`. Returns canned replies in order.
public actor ScriptedLanguageModel: LanguageModelProvider {
    private var replies: [String]
    private let available: Bool
    /// Replies chosen by a marker in the instructions (e.g. "JUMP:" for the path agent). Not consumed.
    private let keyed: [String: String]
    /// For a keyed reply, words the prompt must contain (any one, case-insensitive) for it to apply.
    /// Otherwise the call fails like an unavailable model, so a canned answer never answers a
    /// different question (the sample angel-investor path for someone who typed another goal).
    private let keyedOnlyFor: [String: [String]]
    public private(set) var receivedPrompts: [String] = []

    public init(
        replies: [String] = [], keyed: [String: String] = [:], keyedOnlyFor: [String: [String]] = [:], available: Bool = true
    ) {
        self.replies = replies
        self.keyed = keyed
        self.keyedOnlyFor = keyedOnlyFor
        self.available = available
    }

    public func isAvailable() async -> Bool {
        available
    }

    public func complete(instructions: String, prompt: String) async throws -> String {
        guard available else { throw AgentError.unavailable }
        receivedPrompts.append(prompt)
        if let match = keyed.first(where: { instructions.contains($0.key) }) {
            if let words = keyedOnlyFor[match.key], !words.contains(where: { prompt.lowercased().contains($0.lowercased()) }) {
                throw AgentError.unavailable
            }
            return match.value
        }
        return replies.isEmpty ? "" : replies.removeFirst()
    }
}

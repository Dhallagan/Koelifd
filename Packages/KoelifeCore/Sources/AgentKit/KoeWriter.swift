import Core
import Foundation
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Writes one of Koe's messages off the phone. The server keeps the prompt; the app sends only
/// the job, the draft and the short lines `KoeEgress.toClaude` allows.
public protocol KoeRemoteWriting: Sendable {
    func write(job: String, draft: String, person: [String: String]) async throws -> String
}

/// The harness loop for Koe's wording: for each upcoming message, build the smallest context
/// (`KoeContext`), ask a model, and keep the rewrite only if it passes `KoeContext.accept`.
/// Every failure keeps the fixed wording, so Koe never goes silent because a model did.
public struct KoeWriter: Sendable {
    private let onDevice: any LanguageModelProvider
    private let remote: (any KoeRemoteWriting)?
    static let timeoutSeconds = 20.0

    public init(onDevice: any LanguageModelProvider, remote: (any KoeRemoteWriting)?) {
        self.onDevice = onDevice
        self.remote = remote
    }

    public var hasRemote: Bool {
        remote != nil
    }

    /// Rewrites for `schedules`, keyed by schedule id. At most `limit` per call.
    public func rewrites(for schedules: [AgentSchedule], in state: LifeState, limit: Int = 4) async -> [String: String] {
        var result: [String: String] = [:]
        let useClaude = state.koe.policy.claudeWrites && remote != nil
        let deviceReady = await onDevice.isAvailable()
        guard useClaude || deviceReady else { return [:] }
        for schedule in schedules.prefix(limit) {
            var text: String? = if useClaude {
                await viaRemote(schedule, in: state)
            } else {
                await viaDevice(schedule, in: state)
            }
            if let text, let accepted = KoeContext.accept(text, for: schedule.text) {
                result[schedule.id] = accepted
            }
        }
        return result
    }

    private func viaDevice(_ schedule: AgentSchedule, in state: LifeState) async -> String? {
        guard let context = KoeContext.build(for: schedule, in: state, allowed: KoeEgress.onDevice) else { return nil }
        let model = onDevice
        return try? await withTimeout(seconds: Self.timeoutSeconds) {
            try await model.complete(instructions: context.instructions, prompt: context.prompt)
        }
    }

    private func viaRemote(_ schedule: AgentSchedule, in state: LifeState) async -> String? {
        // A follow-up quotes the person's own reason, which never leaves the phone.
        guard let remote, KoePlan.mayLeaveDevice(schedule), KoeContext.skills[KoeRuntime.label(schedule.task)] != nil else { return nil }
        let person = Self.person(from: state)
        let job = KoeRuntime.label(schedule.task)
        let draft = schedule.text
        return try? await withTimeout(seconds: Self.timeoutSeconds) {
            try await remote.write(job: job, draft: draft, person: person)
        }
    }

    /// Only the fields Claude may see.
    static func person(from state: LifeState) -> [String: String] {
        let game = state.koe.game
        let fields: [String: String] = [
            "identity": state.direction.identity, "stakes": game.stakes, "win": game.win, "mission": game.mission,
            "boss": game.boss?.title ?? "",
        ]
        return fields.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

/// Koe's server on Vercel (`server/`): the Claude writer and the push scheduler.
public struct KoeServerClient: KoeRemoteWriting {
    public typealias Send = ClaudeProxyPathMapper.Send

    private let baseURL: URL
    private let token: String
    private let send: Send

    public init(baseURL: URL, token: String, send: Send? = nil) {
        self.baseURL = baseURL
        self.token = token
        self.send = send ?? { request in try await URLSession.shared.data(for: request) }
    }

    /// From `KoelifeServerHost` / `KoelifeServerToken` (filled by `Secrets.local.xcconfig`), or nil.
    public static func fromBundle(_ info: [String: Any]?) -> Self? {
        guard let host = (info?["KoelifeServerHost"] as? String)?.trimmingCharacters(in: .whitespaces),
              !host.isEmpty, !host.hasPrefix("$("), let url = URL(string: "https://" + host), url.host?.isEmpty == false,
              let token = (info?["KoelifeServerToken"] as? String)?.trimmingCharacters(in: .whitespaces),
              !token.isEmpty, !token.hasPrefix("$(")
        else { return nil }
        return Self(baseURL: url, token: token)
    }

    private struct WriteBody: Encodable {
        let job: String
        let draft: String
        let person: [String: String]
    }

    private struct Reply: Decodable {
        let text: String
    }

    public func write(job: String, draft: String, person: [String: String]) async throws -> String {
        let data = try await post("api/koe/write", body: WriteBody(job: job, draft: draft, person: person))
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw AgentError.unreadableResponse }
        return reply.text
    }

    /// Hands the server the next few days of Koe's messages and the push token.
    public func sync(_ snapshot: KoeCloudSnapshot) async throws {
        _ = try await post("api/koe/sync", body: snapshot)
    }

    private func post(_ path: String, body: some Encodable) async throws -> Data {
        var request = URLRequest(url: baseURL.appending(path: path), timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(body)
        let (data, response) = try await send(request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200 ..< 300).contains(status) else {
            throw AgentError.unavailable
        }
        return data
    }
}

/// Claude straight from the app with the key in `Secrets.local.xcconfig`, for Dylan's internal
/// builds only (ADR 0003 amendment). Same prompt as the server's `/api/koe/write`.
public struct AnthropicDirectKoeWriter: KoeRemoteWriting {
    public typealias Send = ClaudeProxyPathMapper.Send
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")
    private let apiKey: String
    private let send: Send

    public init(apiKey: String, send: Send? = nil) {
        self.apiKey = apiKey
        self.send = send ?? { request in try await URLSession.shared.data(for: request) }
    }

    public static func fromBundle(_ info: [String: Any]?) -> Self? {
        guard let key = (info?["KoelifeAnthropicKey"] as? String)?.trimmingCharacters(in: .whitespaces), key.hasPrefix("sk-ant-")
        else { return nil }
        return Self(apiKey: key)
    }

    public func write(job: String, draft: String, person: [String: String]) async throws -> String {
        guard let endpoint = Self.endpoint else { throw AgentError.unavailable }
        let skill = KoeContext.skills[job]?.instructions ?? ""
        let lines = person.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
        let body: [String: Any] = [
            "model": AnthropicDirectPathMapper.model,
            "max_tokens": 2000,
            "system": KoeContext.persona + "\n\nThis job: " + skill,
            "output_config": ["effort": "low"],
            "messages": [["role": "user", "content": "<person>\n\(lines)\n</person>\n\nDraft: \(draft)"]],
        ]
        var request = URLRequest(url: endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await send(request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200 ..< 300).contains(status) else {
            throw AgentError.unavailable
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              json["stop_reason"] as? String != "refusal",
              let content = json["content"] as? [[String: Any]]
        else { throw AgentError.unreadableResponse }
        return content.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
    }
}

/// Hands Koe's upcoming messages to a server that pushes them while the app is closed.
public protocol KoeCloudSyncing: Sendable {
    func sync(_ snapshot: KoeCloudSnapshot) async throws
}

extension KoeServerClient: KoeCloudSyncing {}

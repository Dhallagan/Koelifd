import AgentKit
import Core
import Foundation
import Testing
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Records what the proxy client sends and answers with a canned status and body.
private final class FakeProxy: Sendable {
    let status: Int
    let body: String
    private let lock = NSLock()
    nonisolated(unsafe) private var requests: [URLRequest] = [] // guarded by `lock`

    init(status: Int = 200, body: String) {
        self.status = status
        self.body = body
    }

    var sent: [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return requests
    }

    func send(_ request: URLRequest) -> (Data, URLResponse) {
        lock.lock()
        requests.append(request)
        lock.unlock()
        let url = request.url ?? URL(fileURLWithPath: "/")
        let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: nil,
            headerFields: nil
        )
        let fallback = URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
        return (Data(body.utf8), response.map { $0 as URLResponse } ?? fallback)
    }
}

private struct FailingRemote: RemotePathMapping {
    func map(destination _: String, startingPoint _: String, context _: String) async throws -> String {
        throw AgentError.unavailable
    }
}

private let claudeReply = """
JUMP: Ship one systems project at a fund
WHY: Hedge funds hire CTOs who have run trading infrastructure.
FIRST: Email two quant engineers by Friday
JUMP: Lead the data platform team
WHY: Ownership of a platform is the usual step before CTO.
FIRST: Write the platform roadmap this month
"""

@Suite("Claude proxy")
struct ClaudeProxyTests {
    private func mapper(_ fake: FakeProxy) throws -> ClaudeProxyPathMapper {
        let base = try #require(URL(string: "https://proxy.example.dev"))
        return ClaudeProxyPathMapper(baseURL: base, token: "app-token") { fake.send($0) }
    }

    @Test("Sends only the goal, starting point and context, with the app token")
    func sendsMinimalRequest() async throws {
        let fake = FakeProxy(body: #"{"reply":"JUMP: A","model":"claude-opus-5-5"}"#)
        let reply = try await mapper(fake).map(destination: "Hedge fund CTO", startingPoint: "Engineer", context: "GOAL: x")
        #expect(reply == "JUMP: A")
        let request = try #require(fake.sent.first)
        #expect(request.url?.absoluteString == "https://proxy.example.dev/v1/path")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer app-token")
        let body = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
        #expect(json == ["destination": "Hedge fund CTO", "startingPoint": "Engineer", "context": "GOAL: x"])
    }

    @Test("A failed status reads as unavailable")
    func failedStatus() async throws {
        let fake = FakeProxy(status: 502, body: #"{"error":"upstream"}"#)
        await #expect(throws: AgentError.unavailable) {
            try await mapper(fake).map(destination: "CTO", startingPoint: "", context: "")
        }
    }

    @Test("Reads its settings from the bundle, and stays off when they're missing")
    func fromBundle() {
        #expect(ClaudeProxyPathMapper.fromBundle(nil) == nil)
        #expect(ClaudeProxyPathMapper.fromBundle(["KoelifeProxyHost": "", "KoelifeProxyToken": "t"]) == nil)
        #expect(ClaudeProxyPathMapper.fromBundle(["KoelifeProxyHost": "$(KOELIFE_PROXY_HOST)", "KoelifeProxyToken": "t"]) == nil)
        #expect(ClaudeProxyPathMapper.fromBundle(["KoelifeProxyHost": "p.workers.dev", "KoelifeProxyToken": ""]) == nil)
        #expect(ClaudeProxyPathMapper.fromBundle(["KoelifeProxyHost": "p.workers.dev", "KoelifeProxyToken": "t"]) != nil)
    }

    @Test("The path agent asks Claude first")
    func remoteFirst() async throws {
        let body = try JSONEncoder().encode(["reply": claudeReply])
        let fake = try FakeProxy(body: #require(String(bytes: body, encoding: .utf8)))
        let local = ScriptedLanguageModel(replies: ["JUMP: local\nJUMP: local two"], available: true)
        let remote = try mapper(fake)
        let agent = PathAgent(model: local, remote: remote)
        let map = try await agent.suggest(destination: "Hedge fund CTO", startingPoint: "", context: "", now: Date())
        #expect(map.jumps.first?.title == "Ship one systems project at a fund")
        #expect(await local.receivedPrompts.isEmpty)
    }

    @Test("Falls back to the on-device model when Claude can't be reached")
    func fallsBack() async throws {
        let local = ScriptedLanguageModel(replies: [claudeReply])
        let agent = PathAgent(model: local, remote: FailingRemote())
        #expect(await agent.isAvailable())
        let map = try await agent.suggest(destination: "Hedge fund CTO", startingPoint: "", context: "", now: Date())
        #expect(map.jumps.count == 2)
        #expect(await local.receivedPrompts.count == 1)
    }

    @Test("With Claude set up, mapping counts as available even without Apple Intelligence")
    func availableWithRemote() async {
        let agent = PathAgent(model: ScriptedLanguageModel(available: false), remote: FailingRemote())
        #expect(await agent.isAvailable())
        #expect(await !PathAgent(model: ScriptedLanguageModel(available: false)).isAvailable())
    }

    @Test("Direct mode calls the Claude API with web search and continues a paused turn")
    func directContinuesPause() async throws {
        let paused = #"{"stop_reason":"pause_turn","content":[{"type":"server_tool_use","id":"s1","name":"web_search","input":{}}]}"#
        let done = try String(bytes: JSONSerialization.data(withJSONObject: [
            "stop_reason": "end_turn", "content": [["type": "text", "text": claudeReply]],
        ]), encoding: .utf8) ?? ""
        let pausedProxy = FakeProxy(body: paused)
        let doneProxy = FakeProxy(body: done)
        let calls = FakeProxy(body: "")
        let mapper = AnthropicDirectPathMapper(apiKey: "sk-ant-test") { request in
            let count = calls.sent.count
            _ = calls.send(request)
            return count == 0 ? pausedProxy.send(request) : doneProxy.send(request)
        }
        let reply = try await mapper.map(destination: "Hedge fund CTO", startingPoint: "Engineer", context: "")
        #expect(PathAgent.parse(reply).count == 2)
        #expect(calls.sent.count == 2)
        let first = try #require(calls.sent.first)
        #expect(first.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(first.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test")
        let body = try #require(first.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        #expect(body["model"] as? String == "claude-opus-5-5")
        let tools = try #require(body["tools"] as? [[String: Any]])
        #expect(tools.first?["type"] as? String == "web_search_20260318")
        let second = try #require(calls.sent.last?.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        #expect((second["messages"] as? [Any])?.count == 2)
    }

    @Test("Direct mode stays off without a real-looking key")
    func directFromBundle() {
        #expect(AnthropicDirectPathMapper.fromBundle(["KoelifeAnthropicKey": ""]) == nil)
        #expect(AnthropicDirectPathMapper.fromBundle(["KoelifeAnthropicKey": "$(KOELIFE_ANTHROPIC_KEY)"]) == nil)
        #expect(AnthropicDirectPathMapper.fromBundle(["KoelifeAnthropicKey": "sk-ant-abc"]) != nil)
    }
}

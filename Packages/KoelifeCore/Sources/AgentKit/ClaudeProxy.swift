import Core
import Foundation
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Maps a path somewhere other than this device, e.g. Claude with web search through our proxy.
/// Returns the reply in PathAgent's JUMP / WHY / FIRST format.
public protocol RemotePathMapping: Sendable {
    func map(destination: String, startingPoint: String, context: String) async throws -> String
}

/// Koelife's backend proxy (`proxy/`, ADR 0003). The proxy holds the Anthropic key and the prompt;
/// the app sends only the goal, the starting point and the reset's year goal, identity and vision lines.
public struct ClaudeProxyPathMapper: RemotePathMapping {
    public typealias Send = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let endpoint: URL
    private let token: String
    private let send: Send

    /// `baseURL` like `https://koelife-proxy.example.workers.dev`; `token` is the proxy's APP_TOKEN.
    public init(baseURL: URL, token: String, send: Send? = nil) {
        endpoint = baseURL.appending(path: "v1/path")
        self.token = token
        self.send = send ?? { request in try await URLSession.shared.data(for: request) }
    }

    /// From build settings (Info.plist keys filled by `Secrets.xcconfig`), or nil when not set up.
    /// The host comes without a scheme; we always use https.
    public static func fromBundle(_ info: [String: Any]?) -> Self? {
        guard let host = (info?["KoelifeProxyHost"] as? String)?.trimmingCharacters(in: .whitespaces),
              !host.isEmpty, !host.hasPrefix("$("),
              let url = URL(string: "https://" + host), url.host?.isEmpty == false,
              let token = (info?["KoelifeProxyToken"] as? String)?.trimmingCharacters(in: .whitespaces),
              !token.isEmpty, !token.hasPrefix("$(")
        else { return nil }
        return Self(baseURL: url, token: token)
    }

    private struct Body: Encodable {
        let destination: String
        let startingPoint: String
        let context: String
    }

    private struct Reply: Decodable {
        let reply: String
    }

    public func map(destination: String, startingPoint: String, context: String) async throws -> String {
        var request = URLRequest(url: endpoint, timeoutInterval: PathAgent.remoteTimeoutSeconds)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(Body(destination: destination, startingPoint: startingPoint, context: context))
        let (data, response) = try await send(request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200 ..< 300).contains(status) else {
            throw AgentError.unavailable
        }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw AgentError.unreadableResponse }
        return reply.reply
    }
}

/// Stands in for Claude in previews, seeded states and tests: always answers `reply`.
public struct ScriptedRemotePathMapper: RemotePathMapping {
    private let reply: String

    public init(reply: String) {
        self.reply = reply
    }

    public func map(destination _: String, startingPoint _: String, context _: String) async throws -> String {
        reply
    }
}

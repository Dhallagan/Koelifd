#if canImport(FoundationModels)
    import FoundationModels

    /// On-device Apple Intelligence model. Nothing leaves the device.
    @available(iOS 26.0, macOS 26.0, *)
    public struct FoundationModelsProvider: LanguageModelProvider {
        public init() {}

        /// Ready to answer now: Apple Intelligence on, the model downloaded, the device eligible.
        public func isAvailable() async -> Bool {
            if case .available = SystemLanguageModel.default.availability {
                return true
            }
            return false
        }

        public func complete(instructions: String, prompt: String) async throws -> String {
            guard await isAvailable() else { throw AgentError.unavailable }
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt)
            return response.content
        }
    }
#endif

/// Used where no model framework exists (Linux, older OS).
public struct UnavailableLanguageModel: LanguageModelProvider {
    public init() {}
    public func isAvailable() async -> Bool {
        false
    }

    public func complete(instructions _: String, prompt _: String) async throws -> String {
        throw AgentError.unavailable
    }
}

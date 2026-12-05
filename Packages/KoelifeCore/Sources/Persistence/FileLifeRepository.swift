import Core
import Foundation

/// Stores the whole state as one JSON document with iOS data protection.
/// See docs/adr/0002-json-document-store.md for why this isn't SwiftData (yet).
public actor FileLifeRepository: LifeRepository {
    private let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `Application Support/Koelife/life.json`
    public static func defaultURL() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return base.appendingPathComponent("Koelife", isDirectory: true).appendingPathComponent("life.json")
    }

    public func load() async throws -> LifeState {
        guard FileManager.default.fileExists(atPath: url.path) else { return LifeState() }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try LifeStateMigrator.migrate(decoder.decode(LifeState.self, from: data))
    }

    public func save(_ state: LifeState) async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(state)
        #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
            try data.write(to: url, options: [.atomic])
        #endif
    }
}

/// Keeps every saved version loadable. Add a step whenever `LifeState.currentVersion` changes.
public enum LifeStateMigrator {
    public enum MigrationError: Error, Equatable {
        case newerThanApp(version: Int)
    }

    public static func migrate(_ state: LifeState) throws -> LifeState {
        guard state.version <= LifeState.currentVersion else {
            throw MigrationError.newerThanApp(version: state.version)
        }
        var migrated = state
        migrated.version = LifeState.currentVersion
        return migrated
    }
}

/// In-memory store for tests, previews and `-ui-testing`.
public actor InMemoryLifeRepository: LifeRepository {
    private var state: LifeState
    private var failNextSave: Bool

    public init(_ state: LifeState = LifeState(), failNextSave: Bool = false) {
        self.state = state
        self.failNextSave = failNextSave
    }

    public struct SaveFailed: Error {}

    public func load() async throws -> LifeState {
        state
    }

    public func save(_ newState: LifeState) async throws {
        if failNextSave {
            failNextSave = false
            throw SaveFailed()
        }
        state = newState
    }
}

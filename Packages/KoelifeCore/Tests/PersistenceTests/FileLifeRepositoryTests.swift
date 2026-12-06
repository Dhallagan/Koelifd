import Core
import Foundation
import Persistence
import Testing

@Suite("File repository")
struct FileLifeRepositoryTests {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("life.json")
    }

    @Test("Missing file loads an empty state")
    func emptyLoad() async throws {
        #expect(try await FileLifeRepository(url: tempURL()).load() == LifeState())
    }

    @Test("Everything saved comes back exactly, including the thread")
    func roundTrip() async throws {
        let url = tempURL()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let dayKey = DayKey(year: 2027, month: 1, day: 15)
        var commitment = Commitment(title: "Write — “daily” 🔥", schedule: .weekly([2, 4]), createdAt: date)
        commitment.history = [CheckIn(day: dayKey, outcome: .notToday, note: "tired", at: date)]
        var state = LifeState(commitments: [commitment], direction: Direction(identity: "I am", antiVision: "a\nb"))
        state.reset = ResetSession(startedAt: date, phase: .day, answers: ["av1": "x"])
        state.thread = [
            ThreadMessage(
                at: date,
                author: .coach,
                text: "Did you write?",
                kind: .checkIn(commitmentID: commitment.id, day: dayKey, answer: nil)
            ),
            ThreadMessage(at: date, author: .coach, text: "", kind: .added(commitmentIDs: [commitment.id], undone: false)),
            ThreadMessage(at: date, author: .coach, text: "card", kind: .futures(day: dayKey)),
        ]
        state.coach.askedCheckIns = ["\(commitment.id)|\(dayKey.id)"]
        try await FileLifeRepository(url: url).save(state)
        #expect(try await FileLifeRepository(url: url).load() == state)
    }

    @Test("A file from a newer app version is refused, not overwritten")
    func newerVersion() async throws {
        let repo = FileLifeRepository(url: tempURL())
        try await repo.save(LifeState(version: LifeState.currentVersion + 1))
        await #expect(throws: LifeStateMigrator.MigrationError.self) {
            try await repo.load()
        }
    }

    @Test("In-memory repository can simulate a failed save")
    func inMemoryFailure() async throws {
        let repo = InMemoryLifeRepository(failNextSave: true)
        await #expect(throws: InMemoryLifeRepository.SaveFailed.self) {
            try await repo.save(LifeState())
        }
        try await repo.save(LifeState(settings: Settings(aiHelpEnabled: false)))
        #expect(try await repo.load().settings.aiHelpEnabled == false)
    }
}

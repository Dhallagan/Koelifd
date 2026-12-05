# 0001 · Koelife v1 plan

Spec: [0001](../specs/0001-koelife-v1.md) · Design: [0001](../design/0001-koelife-v1.md) · Architecture: [ADR 0001](../adr/0001-architecture.md), [ADR 0002](../adr/0002-json-document-store.md)

## Modules

| Module | Types |
| --- | --- |
| Core | `LifeState`, `Commitment`, `Schedule`, `DayKey`, `ResetSession`, `PlanDraft`, `ResetFlow`, `Prompts`, `Agenda`, `CheckInVoice`, `CommitmentParser`, `CoachEngine`, `ThreadMessage`, `TwoFutures`, `PathMap`, `PathPlanner`, `NotificationPlanner` |
| Persistence | `FileLifeRepository`, `LifeStateMigrator`, `InMemoryLifeRepository` |
| AgentKit | `LanguageModelProvider`, `FoundationModelsProvider`, `ScriptedLanguageModel`, `PlanAgent`, `CaptureAgent`, `PathAgent` |
| LifeKit | `LifeStore`, `Samples`, `MemoryRepository`, `LifeStore.preview/seeded` |
| FeatureReset | `ResetView`, `MorningView`, `DayView`, `InterruptSheet`, `EveningView`, `PlanFormView` |
| FeatureCoach | `CoachView`, `MessageView`, `CommitmentsSheet` |
| FeatureFutures | `FuturesView`, `TodayVotes`, `ShareCard`, `ShareSheet`, `PathSection`, `PathTimeline`, `PathEditor` |
| App | `KoelifeApp`, `RootView`, `AppDelegate` (notification actions), `UserNotificationScheduler`, `StateSeeder` |

## Data flow

View → `LifeStore` intent → pure Core function on `inout LifeState` → debounced save + `NotificationPlanner.plan` → `UNUserNotificationCenter`. Notification actions → `AppDelegate` → the same store intents → immediate flush.

## Tests

- Core: parser, agenda, coach, reset, notification plan, path (Swift Testing, UTC calendar, fixed dates).
- Persistence: round trip, migration, newer-than-app.
- AgentKit: plan/capture/path parsing, prompt wrapping, timeouts, unavailable model.
- LifeKit: store load, autosave, save failure + retry, finish reset, capture, plan suggestion, path draft/save/complete.
- UI (XCUITest): reset start, evening → coach, check-in Done, map a path, accessibility audit, launch performance.

## Still to verify on macOS

First compile of KoelifeKit and the App target (written on Linux without a Swift toolchain), the UI tests, and every state in the state map via `/verify-app`.

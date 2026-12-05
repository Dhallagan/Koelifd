---
name: ios-testing
description: Write and run tests for the Koelife iOS app with Swift Testing (unit/integration), in-memory SwiftData, fakes for dependencies, and XCUITest for critical flows. Use when adding tests, mapping acceptance criteria to tests, fixing a failing or flaky test, or before opening a PR.
argument-hint: "[type or feature to test]"
---

# Test the app

## Pyramid

| Layer | Framework | Where | Speed |
| --- | --- | --- | --- |
| Unit (Core, models, prompts) | Swift Testing | `Packages/KoelifeKit/Tests/*` | ms, runs on every change |
| Integration (repositories, SwiftData) | Swift Testing + in-memory store | same | fast |
| UI (critical journeys only) | XCTest / `XCUIApplication` | `UITests/` | slow, keep few |

Every acceptance criterion in the spec maps to at least one test. Name tests after behaviour, not methods.

## Swift Testing patterns

```swift
import Testing
@testable import FeatureToday
import Core

@MainActor
@Suite("Today")
struct TodayModelTests {
    let repo = FakeFocusRepository()
    let clock = FixedClock(.march1)

    @Test("AC1: shows today's items")
    func loadsTodaysItems() async {
        repo.stub = [.sample]
        let model = TodayModel(repository: repo, clock: clock)
        await model.load()
        #expect(model.state == .loaded([.sample]))
    }

    @Test("AC3: shows an error when loading fails")
    func failure() async {
        repo.error = TestError.boom
        let model = TodayModel(repository: repo, clock: clock)
        await model.load()
        guard case .failed = model.state else { Issue.record("expected failure"); return }
    }

    @Test(arguments: [0, 1, 5])
    func streak(days: Int) { #expect(Streak(days: days).isValid) }
}
```

- Use `#expect` for checks and `try #require` to unwrap or stop early.
- Use `@Test(arguments:)` instead of loops. Use `.tags(...)` for grouping and `.timeLimit(.minutes(1))` for anything async.
- Fakes, not mocks: a small hand-written type per protocol in `Tests/TestSupport`, recording calls and returning stubs.
- Inject time (`DateProviding`), randomness and IDs. No `sleep`, no real network, no real LLM.
- For AgentKit, use a `ScriptedLanguageModel` fake that returns canned responses and tool calls; assert on the tools requested and the final state, not exact prose.
- SwiftData: build a `ModelContainer` with `ModelConfiguration(isStoredInMemoryOnly: true)` per test.

## UI tests

- Only the critical paths (onboarding, create goal, daily check-in). Launch with `app.launchArguments = ["-ui-testing"]` so the composition root swaps in in-memory storage and a scripted model.
- Find elements by `accessibilityIdentifier`, never by visible text that is localized.
- Wait with `waitForExistence(timeout:)`, never `sleep`.
- Add one `XCUIApplication().performAccessibilityAudit()` per main screen (see `/ios-accessibility`).

## Running

```bash
swift test --package-path Packages/KoelifeKit                        # all package tests
swift test --package-path Packages/KoelifeKit --filter TodayModelTests
xcodebuild test -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" \
  -only-testing:KoelifeUITests | xcbeautify
```

On a Linux cloud session only Linux-safe targets (`Core`) can run. Say so in the PR and leave the rest to CI or a Mac.

## Flaky test triage

1. Re-run just that test 10 times (`-test-iterations 10 -run-tests-until-failure`).
2. Look for shared state, real time, ordering assumptions, missing `await`, or main-actor races.
3. Fix the cause. Never disable, skip, or loosen an assertion to get green.

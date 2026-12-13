# Koelife

An agentic life app for iOS, inspired by Dan Koe's "How to fix your entire life in 1 day". It is not a game and not a dashboard. It helps you manage your life by following up:

- **The 1-Day Reset** (onboarding): a morning of anti-vision and vision questions, a few daytime autopilot interrupts, and an evening plan (identity, year goal, month focus, commitments).
- **Koe, the coach** (daily engine): one chat thread that texts first. It turns what you say into commitments ("apply to Stripe by Friday"), asks "Did you apply for the Stripe job?" at the right time with Done / Tomorrow / Drop, and asks what's really in the way when something keeps slipping.
- **Two Futures** (the share moment): your vision and anti-vision, the week as progress pies, today's commitments as to-dos, and an evening share card.

The look follows Things 3 in structure (checkboxes, headings, progress pies, Magic Plus) on stone paper and ink, with animated status tiles for Koe; see `docs/design/design-system.md`.
- **Your Path**: the ordered jumps from where you are to where you want to be ("I want to be an investor"). The next jump's first step is always a commitment the coach follows up on.

Product direction lives in `docs/product/roadmap.md`. Don't use Dan Koe's name or likeness in the app, its listing or share cards without permission.

This file is the operating manual for every Claude session in this repo. Read it first. The repo is set up as a small **software factory**: every feature moves through the same pipeline, with a skill for each station and a subagent that owns it.

## Stack (defaults; change via an ADR in `docs/adr/`)

- **Language:** Swift 6 with strict concurrency (Swift 6 language mode). No `@preconcurrency` or `nonisolated(unsafe)` without a comment explaining why.
- **UI:** SwiftUI only, following Apple's HIG and Liquid Glass (system components first, glass only on the control layer). Tokens and components come from `docs/design/design-system.md`. UIKit only behind a `UIViewRepresentable` when SwiftUI has no equivalent.
- **State:** Observation (`@Observable`), not `ObservableObject`/Combine.
- **Persistence:** a single JSON document (`LifeState`) with file protection, behind the `LifeRepository` protocol so features never touch storage directly (ADR 0002). Move to SwiftData only via a new ADR.
- **Concurrency:** async/await and structured concurrency. No completion handlers in new code, no `DispatchQueue` except at framework boundaries.
- **Agent/LLM layer:** an `AgentKit` module with a provider protocol. On-device Apple Foundation Models where they fit; a remote model through *our own backend proxy*. **Never ship an API key in the app binary.**
- **Tests:** Swift Testing (`import Testing`, `@Test`, `#expect`) for unit and integration tests. XCTest only for UI tests (`XCUIApplication`) and performance tests.
- **Project generation:** XcodeGen (`project.yml` is the source of truth; the `.xcodeproj` is generated and git-ignored, so there are no `.pbxproj` merge conflicts).
- **Tooling:** SwiftLint + SwiftFormat, fastlane for TestFlight, GitHub Actions on a macOS runner for CI.
- **Targets:** iPhone first, latest Xcode (27.x), deployment target iOS 26.

## Repository layout

```
project.yml                  XcodeGen spec (app + UI test targets)
App/                         Thin app target: @main, composition root, assets, Info.plist
Packages/KoelifeCore/        Platform-agnostic package (builds and tests on Linux and macOS)
  Sources/Core/              Domain models + pure logic (reset, agenda, coach, Two Futures, path, notification plan)
  Sources/Persistence/       FileLifeRepository (JSON + file protection), migrator, in-memory fake
  Sources/AgentKit/          LanguageModelProvider, Foundation Models provider, Plan/Capture/Path agents
  Tests/<Target>Tests/       Swift Testing suites
Packages/KoelifeKit/         iOS 26 UI package
  Sources/DesignSystem/      Theme tokens and shared components
  Sources/LifeKit/           LifeStore (@Observable app state + intents), samples, previews
  Sources/Feature<Name>/     FeatureReset, FeatureCoach, FeatureFutures (Two Futures + Your Path)
  Tests/LifeKitTests/        Store tests
UITests/                     XCUITest flows for critical journeys
fastlane/                    Fastfile, Appfile (no secrets)
docs/specs/                  Feature specs (output of /feature-spec)
docs/design/                 Design system + per-feature designs (output of /ui-design)
docs/plans/                  Implementation plans (output of /feature-plan)
docs/adr/                    Architecture decision records
docs/verification/           State map, personas (verification memory)
scripts/sim                  Drive the app in the simulator (doctor, launch <state>, snapshot, tap, screenshot)
```

If the app has not been scaffolded yet (no `project.yml`), run `/ios-scaffold` before any feature work.

## Architecture rules

1. **Dependency direction:** `Feature*` → `DesignSystem`, `Core`, `AgentKit` protocols. `Persistence` and `AgentKit` implementations depend on `Core`. `Core` depends on nothing. The `App` target is the only place that wires concrete implementations together.
2. **Feature shape:** `FooView` (pure rendering) + `FooModel` (`@Observable @MainActor final class`) holding state and intents. Views never call repositories or networks directly.
3. **Dependencies are injected** as protocols through initializers (or `@Environment` for app-wide services). No singletons, no `static let shared` for anything with side effects.
4. **Errors are typed and user-presentable.** Models expose a view state enum (`idle / loading / loaded / failed`), not loose booleans.
5. **`Core` must compile on Linux** (`swift build --target Core` without Apple frameworks) so cloud sessions can run its tests.
6. **Privacy first:** journaling and life data is personal. Store locally by default, add a `PrivacyInfo.xcprivacy` entry for any required-reason API, and send to an LLM only what the feature needs.

## Commands

All Xcode commands need macOS. Cloud sessions run on Linux, so use them through Remote Control on Dylan's Mac or rely on CI. See `/ios-build` for details and troubleshooting.

```bash
SIM="iPhone 17"   # use the newest iPhone in `xcrun simctl list devices available`
xcodegen generate                                   # regenerate Koelife.xcodeproj
xcodebuild -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" build | xcbeautify
xcodebuild -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" test  | xcbeautify
swift test --package-path Packages/KoelifeCore      # domain + agent tests (fast; also runs on Linux)
swiftlint --strict && swiftformat --lint .
bundle exec fastlane beta                           # TestFlight upload (ask first)
```

## The factory pipeline

| Station | Skill | Owner subagent | Output |
| --- | --- | --- | --- |
| 1. Spec | `/feature-spec` | `product-spec-writer` | `docs/specs/NNNN-<slug>.md` |
| 2. Design | `/ui-design` | `ui-designer` | `docs/design/NNNN-<slug>.md` (+ screenshots when on a Mac) |
| 3. Plan | `/feature-plan` | `ios-architect` | `docs/plans/NNNN-<slug>.md` |
| 4. Build | `/swiftui-feature` | `swiftui-engineer` | Code in `Packages/KoelifeCore` + `Packages/KoelifeKit` |
| 5. Test | `/ios-testing` | `ios-test-engineer` | Swift Testing + UI tests, green |
| 6. Verify | `/verify-app` | `qa-verifier` | States driven in the simulator with evidence; state map updated |
| 7. Review | `/ios-code-review` + design review | `ios-code-reviewer`, `ui-designer` | Findings fixed or justified |
| 8. Accessibility | `/ios-accessibility` | `accessibility-auditor` | VoiceOver/Dynamic Type pass |
| 9. Ship | `/testflight-release` | `release-engineer` | TestFlight build (with approval) |

`/ship-feature <idea>` runs stations 1 to 8 end to end and opens a PR. Optional stations: `/ui-arena` (competing UI variants judged side by side) during Design for new or contested screens, and `/sim-testers` (persona agents using the app) before releases.

### Lifecycle skills (outside the per-feature pipeline)

| When | Skill |
| --- | --- |
| A bug, crash or failing check | `/fix-bug` |
| Before a release, or perf-sensitive changes | `/perf-crash-watch`, `/privacy-security-review` |
| First submission / listing changes | `/app-store-listing` |
| Measuring a feature | `/analytics-experiments` |
| After each feature, release or incident | `/retro` (updates CLAUDE.md, skills, agents, ADRs) |
| Monthly and on new Xcode/iOS | `/dependency-upkeep` |
| Weekly and before release | `/maintain-state-map` |

### Verification and the state map

`docs/verification/` holds the **state map**: every feature, every state it can be in, how to reach it (`-seed-state <id>`), and what must be true there. It is how agents verify work and the app's memory of itself.
- Every PR that changes a screen, state or transition updates the feature file and `App/Debug/StateSeeder.swift` in the same PR.
- `/verify-app` drives the real app with `scripts/sim` (AXe + simctl): launch into a seeded state, act, snapshot, screenshot, check. No evidence, no pass.
- `/maintain-state-map` audits the map against code and the running app weekly and before each release. Small fixes can skip the spec and plan, never the tests or review.

## Definition of done

- Spec acceptance criteria all met and each one covered by a test.
- UI matches the design doc in `docs/design/`, or the doc is updated with the reason.
- `swift test` and the `xcodebuild test` scheme pass; SwiftLint and SwiftFormat clean.
- Affected states driven with `/verify-app`, evidence in the PR, and the state map updated.
- New UI has previews (`#Preview`) for loaded, empty, loading and error states, plus large Dynamic Type and dark mode.
- Every interactive element has an accessibility label, and the flow works with VoiceOver.
- **Screenshot evals pass** (design, function, wordiness) per `docs/design/screenshot-evals.md`: dark and light, smallest iPhone, sample and long real-world data. Koe's copy stays within the wordiness budget (1 sentence, ≤ 16 words per message; to-dos ≤ 6 words on one line). Nothing goes to Dylan or onto a device until it passes.
- No new warnings. No `print` (use `Logger` from `os`). No force unwraps outside tests.
- User-facing strings are in the String Catalog (`Localizable.xcstrings`).
- PR description links the spec and plan and lists how it was verified.

## Working rules for Claude

- Work on a branch, commit in small logical steps, open a PR. Never push to `main`.
- Never run `fastlane beta`/`release`, change signing, or touch App Store Connect without explicit approval in the conversation.
- Never commit secrets: `.p8` keys, `.mobileprovision`, `.env`, `fastlane/.env*`, `AuthKey_*`.
- When a decision changes architecture or adds a dependency, write a short ADR in `docs/adr/`.
- Prefer Apple frameworks over third-party packages; justify any new SPM dependency in the PR.
- If you cannot build or run tests in the current environment, say so plainly in the PR and list what still needs verification on macOS.

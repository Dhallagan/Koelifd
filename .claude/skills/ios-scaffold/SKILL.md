---
name: ios-scaffold
description: Bootstrap the Koelife iOS project from nothing (XcodeGen project.yml, thin App target, local KoelifeKit Swift package with Core/Persistence/AgentKit/DesignSystem modules, UI tests, SwiftLint/SwiftFormat, fastlane, GitHub Actions CI). Use once when project.yml does not exist yet, or to add a missing piece of that foundation.
---

# Scaffold the iOS project

Run this once on a fresh repo. It creates the foundation described in `CLAUDE.md`. Templates live next to this file in `templates/`.

## Steps

1. **Check state.** If `project.yml` already exists, stop and only add what is missing.
2. **Copy templates** into the repo root:
   - `templates/project.yml` → `project.yml`
   - `templates/Package.swift` → `Packages/KoelifeKit/Package.swift`
   - `templates/swiftlint.yml` → `.swiftlint.yml`
   - `templates/swiftformat` → `.swiftformat`
   - `templates/gitignore` → append to `.gitignore`
   - `templates/Fastfile` → `fastlane/Fastfile`; create `fastlane/Appfile` with `app_identifier("app.koelife.Koelife")` and `Gemfile` with `gem "fastlane"`
   - `templates/ios.yml` → `.github/workflows/ios.yml`
3. **Create the app target** in `App/`:
   - `KoelifeApp.swift`: `@main` app that builds the composition root (`AppDependencies`) and shows a `RootView` with a `TabView`. Reads `-ui-testing` from `ProcessInfo` to swap in in-memory storage and a scripted language model.
   - `Assets.xcassets` (AppIcon, AccentColor), `Localizable.xcstrings`, `PrivacyInfo.xcprivacy`.
   - `Debug/StateSeeder.swift` (compiled only in Debug): reads `-seed-state <id>` and loads fixtures plus a navigation path for each state ID in `docs/verification/`.
4. **Create package sources**, each with one placeholder type and one Swift Testing test so every target builds:
   - `Core`: `DateProviding` protocol + `SystemClock`; a first domain type (e.g. `Goal`). No Apple-only imports.
   - `Persistence`: `ModelContainer` factory (`inMemory:` flag), first repository.
   - `AgentKit`: `LanguageModelProvider` protocol (`func respond(to: AgentRequest) async throws -> AsyncThrowingStream<AgentEvent, Error>`), `ScriptedLanguageModel` fake, `Prompts` namespace.
   - `DesignSystem`: spacing/typography tokens and semantic colors.
   - `Tests/TestSupport`: `FixedClock` and fakes.
5. **UI tests:** `UITests/LaunchTests.swift` that launches with `-ui-testing` and runs `performAccessibilityAudit()`.
6. **Verification:** make `scripts/sim` executable, add `brew install cameroncooke/axe/axe` to the setup notes, create `docs/verification/state-map.md` if missing.
7. **Docs:** `docs/adr/0001-architecture.md` recording the stack choices in `CLAUDE.md`.
8. **Verify (macOS):** `xcodegen generate`, then build and test per `/ios-build`. On Linux, run `swift build --target Core` if a Swift toolchain exists and state that the rest needs CI or a Mac.
9. Commit as `chore: scaffold iOS project` and open a PR.

## Notes

- Bundle ID `app.koelife.Koelife` is a placeholder. Ask before registering anything with Apple; change it in `project.yml` and `fastlane/Appfile` together.
- Pin the Xcode version in CI (`xcode-version` in `ios.yml`) to the one used locally; update both together.
- Leave `DEVELOPMENT_TEAM` empty in `project.yml`; signing for release comes from fastlane match.

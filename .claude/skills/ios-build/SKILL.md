---
name: ios-build
description: Build, run, lint and test the Koelife iOS app with XcodeGen, xcodebuild, simctl, SwiftLint and SwiftFormat, and diagnose build failures. Use when compiling, running the app in a simulator, fixing build or signing errors, or checking CI.
---

# Build and run

## Where builds can run

- **macOS with Xcode** (Dylan's Mac via Remote Control, or CI): everything below works.
- **Linux cloud session:** no Xcode, no simulator. You can edit code, run `swift build`/`swift test` for Linux-safe targets (`Core`) if a Swift toolchain is installed, and push so CI builds the rest. Never claim an iOS build passed unless you saw it pass.

Check first: `uname -s && (xcodebuild -version || swift --version)`.

## Everyday commands (macOS)

```bash
SIM="iPhone 17"                       # pick the newest from: xcrun simctl list devices available
xcodegen generate                     # after editing project.yml or adding/removing files in App/ or UITests/
xcodebuild -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" build | xcbeautify
xcodebuild -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" test  | xcbeautify
swift test --package-path Packages/KoelifeKit
swiftlint --strict
swiftformat --lint .                  # `swiftformat .` to fix
```

Run in the simulator and grab a screenshot to check UI changes:

```bash
xcodebuild -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" -derivedDataPath build/DD build
xcrun simctl boot "$SIM" 2>/dev/null; open -a Simulator
xcrun simctl install booted build/DD/Build/Products/Debug-iphonesimulator/Koelife.app
xcrun simctl launch booted app.koelife.Koelife
xcrun simctl io booted screenshot /tmp/koelife.png
xcrun simctl ui booted appearance dark          # check dark mode
xcrun simctl ui booted content_size extra-extra-extra-large   # check Dynamic Type
```

Useful extras: `-resultBundlePath build/Test.xcresult` (inspect with `xcrun xcresulttool`), `-enableCodeCoverage YES`, `-parallel-testing-enabled YES`, `-skipMacroValidation` for CI.

## Diagnosing failures

1. Read the **first** error, not the last. Pipe through `xcbeautify` or `grep -E "error:|warning:"`.
2. Common causes:
   - *"Cannot find X in scope"* after adding a file: run `xcodegen generate` (app target) or check the package target's `dependencies` in `Package.swift`.
   - Swift 6 concurrency errors (`Sendable`, `main actor-isolated`): fix isolation properly (make the type `Sendable`, move work to an actor, annotate `@MainActor`). Don't silence with `@unchecked Sendable` without a justification comment.
   - SwiftData schema errors at launch: missing migration stage, or a `@Model` changed in place.
   - Stale build: `rm -rf build/DD ~/Library/Developer/Xcode/DerivedData/Koelife-*` then rebuild.
   - Package resolution: `xcodebuild -resolvePackageDependencies`, and commit `Package.resolved`.
   - Simulator not found: list with `xcrun simctl list devices available` and update `$SIM`.
3. Signing errors on simulator builds mean a setting leaked into Debug; simulator builds need no signing. Device and release signing is handled by fastlane match (see `/testflight-release`). Don't change signing settings without asking.

## CI

`.github/workflows/ios.yml` (added by `/ios-scaffold`) runs lint, package tests and the app test scheme on a macOS runner for every PR. When CI fails, fetch the log, reproduce the first error locally if you can, fix the cause, and push. Never skip or disable a check to get green.

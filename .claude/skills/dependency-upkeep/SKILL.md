---
name: dependency-upkeep
description: Keep Koelife's toolchain and dependencies current — Xcode and iOS SDK, Swift version, deployment target, simulators in CI, SPM packages, Ruby gems/fastlane, GitHub Actions and Homebrew tools — with one small PR per upgrade, release notes read, and the full test and verification suite green. Use monthly, when a new Xcode/iOS ships, or when a security advisory affects a dependency.
---

# Dependency upkeep

## Cadence

- **Monthly:** SPM packages (`Package.resolved`), Gemfile.lock (fastlane), GitHub Actions versions, Homebrew tools (xcodegen, swiftlint, swiftformat, xcbeautify, axe).
- **Each Xcode release:** new Xcode on CI first, then locally. Each major iOS (June beta → September GM): build against the beta SDK in a branch, adopt new design or API changes, decide on raising the deployment target (keep N-1 unless an ADR says otherwise).
- **Immediately:** security advisories.

## Steps

1. Check what's current: `xcodebuild -version`, `swift package show-dependencies --package-path Packages/KoelifeKit`, `bundle outdated`, Actions versions in `.github/workflows/`. Use web search for release notes and breaking changes; don't rely on memory.
2. One upgrade per PR (or one cohesive group), titled `chore(deps): <what> <from> → <to>`.
3. Read the release notes and list breaking changes in the PR.
4. Keep the versions consistent everywhere they're pinned: `project.yml`, `Package.swift`, `.github/workflows/ios.yml` (`runs-on`, `xcode-version`), `.swiftformat` (`--swiftversion`), CLAUDE.md "Stack".
5. Run the full suite, `/verify-app` on the main states, and the perf tests. Fix new warnings.
6. Prefer removing a dependency to upgrading it when Apple frameworks now cover it.

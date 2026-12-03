# Koelife

An agentic life app for iOS: clarify your vision, choose a few goals that matter, and let an agent help you turn them into daily focus and reflection.

## How this repo is built

The repo is set up as a software factory for Claude Code. `CLAUDE.md` holds the architecture and rules; `.claude/skills/` holds one skill per pipeline station and `.claude/agents/` the subagent that owns it.

| Command | What it does |
| --- | --- |
| `/ios-scaffold` | One-time bootstrap: XcodeGen project, KoelifeKit package, lint, fastlane, CI |
| `/ship-feature <idea>` | Runs spec → design → plan → build → test → review → accessibility → PR |
| `/feature-spec`, `/ui-design`, `/feature-plan` | Individual stations, writing to `docs/specs`, `docs/design` and `docs/plans` |
| `/swiftui-feature`, `/ios-testing`, `/ios-build` | Implementation, tests, build and run |
| `/ios-code-review`, `/ios-accessibility` | Quality gates before a PR |
| `/verify-app`, `/maintain-state-map` | Drive the real app against the state map; keep the map true |
| `/ui-arena` | Competing UI variants rendered side by side and judged |
| `/sim-testers` | Persona agents use the app like real people and report friction |
| `/fix-bug`, `/perf-crash-watch`, `/privacy-security-review` | Bugs, performance and crashes, privacy and security |
| `/app-store-listing`, `/analytics-experiments` | Store listing and screenshots; measuring features |
| `/retro`, `/dependency-upkeep` | Teach the factory its lessons; keep the toolchain current |
| `/testflight-release` | Version, changelog and TestFlight upload (asks for approval) |

Subagents: `product-spec-writer`, `ui-designer`, `ios-architect`, `swiftui-engineer`, `ios-test-engineer`, `ios-code-reviewer`, `accessibility-auditor`, `release-engineer`, `qa-verifier`, `sim-tester`, `arena-judge`.

Building needs macOS with Xcode. Cloud sessions can edit code and run Linux-safe package tests; CI builds and tests the full app on a macOS runner.

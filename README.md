# Koelife

The app for "How to fix your entire life in 1 day". Do the day once, then an agent follows up on what you said you'd do.

- **The 1-Day Reset**: morning questions, daytime interrupts, an evening plan.
- **Koe**: a coach thread that texts first ("Did you apply for the Stripe job?") with Done / Tomorrow / Drop, right from the notification.
- **Two Futures**: the life you're building vs the life you refuse, today's votes, and a share card.
- **Your Path**: the jumps from where you are to where you want to be; the next one is always being followed up.

All data stays on the iPhone. AI help runs on device with Apple Foundation Models.

## Run it

Needs a Mac with Xcode 26 or later and Homebrew.

```bash
brew install xcodegen
xcodegen generate
open Koelife.xcodeproj        # pick an iPhone simulator, press Run
```

On your own iPhone: in Xcode select the Koelife target → Signing & Capabilities → choose your team (a free Apple ID works), plug in the phone, pick it as the destination and Run. Apple Intelligence must be on for the AI help; everything else works without it.

Jump straight to a screen in the simulator: `scripts/sim launch coach.active` (see `docs/verification/state-map.md` for all states).

## How this repo is built

The repo is set up as a software factory for Claude Code. `CLAUDE.md` holds the architecture and rules; `.claude/skills/` holds one skill per pipeline station and `.claude/agents/` the subagent that owns it.

| Command | What it does |
| --- | --- |
| `/ios-scaffold` | One-time bootstrap (already done): XcodeGen project, packages, lint, fastlane, CI |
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

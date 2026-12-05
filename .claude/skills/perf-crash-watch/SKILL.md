---
name: perf-crash-watch
description: Measure and guard Koelife performance (launch time, hangs, memory, scroll and typing smoothness, energy) with XCTest metrics and Instruments, and triage crashes and hangs from TestFlight and Xcode Organizer into fixes. Use before a release, after changes to launch, persistence or large lists, or when crashes or hang reports come in.
---

# Performance and crash watch

## Budgets (iPhone, Release build)

| Metric | Budget | How |
| --- | --- | --- |
| Cold launch to first interactive frame | < 400 ms | `XCTApplicationLaunchMetric` in `UITests/PerformanceTests.swift` |
| Hangs | none > 250 ms on main paths | Instruments *Hangs*, `MXHangDiagnostic` |
| Typing in a 5,000-word answer | no dropped frames | `XCTOSSignpostMetric` around editor updates |
| Memory after the full reset flow | < 120 MB | `XCTMemoryMetric` |
| Save latency (SwiftData) | < 50 ms p95 | signposts in `Persistence` |

Keep baselines in the test plan; a regression > 10 % fails the perf job.

## Measure

```bash
xcodebuild test -scheme Koelife -destination "platform=iOS Simulator,name=$SIM" -only-testing:KoelifeUITests/PerformanceTests
xcrun xctrace record --template 'Time Profiler' --launch -- build/DD/Build/Products/Release-iphonesimulator/Koelife.app
```
Simulator numbers are for trends only; confirm budgets on a device before release.

## Crashes and hangs

1. Collect: Xcode Organizer (Crashes, Hangs, Energy), TestFlight feedback, and `MetricKit` payloads the app logs locally (`MXMetricManager` subscriber in the App target, no network upload without consent).
2. Symbolicate (dSYMs are uploaded by `fastlane beta`), group by top frame, rank by affected users.
3. Each top issue → `/fix-bug` with the crash as evidence.
4. Common SwiftUI causes to check first: main-actor work in `body`, unbounded `@Query` results, SwiftData saves in loops, `Task` leaks, force unwraps.

---
name: fix-bug
description: Triage and fix a Koelife bug end to end — reproduce it from a state in the state map, write a failing test, fix the root cause, verify in the simulator, and add a regression check. Use for any bug report, crash, TestFlight feedback item, or failing check that points at product code.
argument-hint: "[bug description, issue, or crash log]"
---

# Fix a bug

1. **Triage.** Severity: *S1* data loss, crash on a main path, privacy leak; *S2* a feature broken with a workaround; *S3* cosmetic. S1 goes first and gets a release note.
2. **Reproduce.** Find the nearest state in `docs/verification/` and reproduce with `scripts/sim launch <state>` plus steps (or a unit test for pure logic). No repro → gather more evidence (logs via `xcrun simctl spawn booted log show --predicate 'subsystem == "app.koelife"' --last 10m`, crash report, device/OS) before guessing.
3. **Failing test first.** A Swift Testing test (or XCUITest for UI-only bugs) that fails for the reported reason. Name it after the behaviour: `@Test("Relaunch keeps unsaved answer")`.
4. **Root cause.** Explain in one or two sentences why it happened. Fix the cause, not the symptom. Check for the same pattern elsewhere (`grep`).
5. **Verify.** Test passes, full suite passes, and `/verify-app` on the affected states passes. Add the reproduction as a state or check in the map if it was missing.
6. **PR.** Title `fix: <behaviour>`. Body: repro steps, root cause, fix, evidence. Link the report.

Never weaken an existing test to make the fix pass. If the bug is in a spec (the app did what the spec said and that was wrong), update the spec too.

---
name: verify-app
description: Prove a Koelife change works by driving the real app in the iOS Simulator with scripts/sim, using the state map in docs/verification to seed states and check what must be true, and collecting screenshot and accessibility-tree evidence. Use after any UI or behaviour change, before opening a PR, and whenever someone asks "does it actually work?".
argument-hint: "[feature, state IDs, or blank for the current diff]"
---

# Verify the app by driving it

Tests prove code paths. This proves the product: launch the app, put it in a known state, do what a user would do, and check what they would see. Needs macOS (Dylan's Mac via Remote Control, or a CI macOS runner). On Linux, say verification is pending and list the exact states to drive.

## Steps

1. **Health check.** `scripts/sim doctor`. Fix anything false (build with `scripts/sim build`, `scripts/sim boot`). Run doctor again after any failed drive before blaming the app.
2. **Pick states.** From the diff, find the affected features in `docs/verification/state-map.md` and list the state IDs to drive. Include neighbours of anything changed (the state before and after each changed transition).
3. **Drive each state:**
   ```bash
   scripts/sim launch reset.morning.q3        # seeded, deterministic
   scripts/sim settle
   scripts/sim snapshot > build/evidence/reset.morning.q3.json
   scripts/sim tap reset.next                 # by accessibilityIdentifier
   scripts/sim settle && scripts/sim screenshot reset.morning.q4
   ```
   Check every "Must be true" item and the global invariants. For each state also run once in dark mode and at `accessibility-extra-extra-extra-large` (`scripts/sim appearance dark`, `scripts/sim textsize ...`).
4. **Screenshot evals.** Score every screenshot on design, function and wordiness per `docs/design/screenshot-evals.md`, in dark and light, on the smallest iPhone, with sample data and the `realistic.long` seed. Count the words in each Koe bubble and on each screen against the budget. Any fail is fixed and re-shot before reporting; never show Dylan a screen that fails.
5. **Judge with evidence.** Read the snapshot JSON for labels, identifiers and values; look at the screenshot for layout. Each check is pass, fail (with evidence path), or blocked (why).
6. **Triage failures:**
   - *Product bug*: fix it (or report it if out of scope) and add a regression test.
   - *Map drift* (the map is wrong, the app is right): update the feature file.
   - *Harness gap* (seeder or `scripts/sim` can't reach the state): fix the seeder or script.
7. **Update the map.** New or changed states, transitions or checks go into `docs/verification/features/<feature>.md` and the seeder in the same PR. Mark states you drove as `live`.
8. **Report** in the PR: a table of state → result → evidence, plus anything blocked.

## Rules

- Prefer `-seed-state` over long click paths. If a state takes more than ~5 taps to reach, add a seed.
- Find elements by `accessibilityIdentifier`. If something has none, that's a bug to fix, not a reason to tap coordinates.
- Never run `scripts/sim reset` without `--dry-run` first; it wipes the app's data on that simulator.
- Evidence stays under `build/evidence/` (git-ignored). Attach to the PR or thread; don't commit it.

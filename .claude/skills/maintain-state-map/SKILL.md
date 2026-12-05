---
name: maintain-state-map
description: Audit and repair Koelife's verification state map (docs/verification) so it matches the code and the running app — check every feature file against source, reconcile states, drive every state live, and fix drift. Use on a schedule (weekly and before every release), after large refactors, or when verification keeps failing for map reasons.
---

# Keep the state map true

A state map rots the moment the app changes. This is the periodic upkeep loop. It edits only `docs/verification/`, the seeder (`App/Debug/StateSeeder.swift`) and `scripts/sim`. It never changes product behaviour; product bugs are reported, not fixed here.

## Pass

1. **Index hygiene.** Every feature in `state-map.md` has a file; every file is in the index; every spec in `docs/specs/` with status Shipped has a feature file; state counts match.
2. **Source wave (parallel, read-only).** One `qa-verifier` subagent per feature file. Each reads the feature file, its spec and design, and the feature's code (views, models, navigation, seeder) and reports:
   - states in code but missing from the map, and states in the map that no longer exist
   - transitions that changed
   - checks that no longer match the code or the spec
   - states that aren't seedable
3. **Reconcile.** Apply the findings. Merge overlapping states into as few as practical; every remaining state must be seedable and have at least one check.
4. **Live pass (macOS).** `scripts/sim doctor`, then drive every state with `/verify-app`. Doctor again after any failure.
5. **Triage** each failure as map drift (fix the map), harness gap (fix seeder or script), or product bug (file an issue or report to the user with evidence; keep it out of this PR).
6. **Stamp.** Set each feature's status to `verified YYYY-MM-DD` when all its states passed.

## Outcome

One of: **clean** (no changes), **changed** (one PR titled "Update state map" listing what drifted), or **blocked** (what stopped the live pass). On Linux, do steps 1–3 and report the live pass as pending.

## Schedule

Suggested: a weekly scheduled run on a Mac or macOS CI, plus always before `/testflight-release`.

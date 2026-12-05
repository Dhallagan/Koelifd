# Verification: state map, personas, evidence

This folder is the app's **materialized memory** for verification: what the app can do, every state it can be in, how to reach each state, and what must be true there. Agents read it before verifying anything and update it whenever the app changes.

- `state-map.md`: index of features and their state IDs. Start here.
- `features/<feature>.md`: one file per feature (states, how to reach them, transitions, checks, gotchas).
- `personas.md`: simulated testers used by `/sim-testers`.
- Evidence (screenshots, accessibility snapshots) goes to `build/evidence/` and is attached to PRs, not committed.

## How states are reached

The app accepts launch arguments in debug builds:

- `-ui-testing`: in-memory storage, scripted language model, notifications stubbed, fixed clock.
- `-seed-state <state-id>`: load fixtures and navigate straight to that state, e.g. `reset.morning.q3`.

Every state ID in the map must be seedable. That keeps verification fast and deterministic: launch into the state, then drive only the steps under test. The seeding code lives in `App/Debug/StateSeeder.swift` (debug builds only) and is the single place that maps a state ID to fixtures and a navigation path.

Drive the app with `scripts/sim` (see `/verify-app`).

## Keeping it true

- Any PR that adds, removes or changes a screen, state or transition updates the matching feature file and seeder in the same PR. Reviewers block PRs that don't.
- `/maintain-state-map` audits the whole map against the code and the running app. Run it at least weekly, and before every release.

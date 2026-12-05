# ADR 0002: JSON document store instead of SwiftData (v1)

Date: 2026-12-03 · Status: accepted · Supersedes the SwiftData default in CLAUDE.md

## Context

CLAUDE.md defaulted to SwiftData. v1's data is one person's small document (a few dozen commitments, a thread of a few hundred messages). Core and Persistence must build and test on Linux, where SwiftData doesn't exist.

## Decision

Persist `LifeState` as one JSON file (`Application Support/Koelife/life.json`) through the `LifeRepository` protocol, using an actor (`FileLifeRepository`) with atomic writes, ISO 8601 dates and `.completeFileProtectionUntilFirstUserAuthentication`. A `version` field and `LifeStateMigrator` handle schema changes; new optional fields decode as nil (tested for `path`).

## Consequences

- Works on Linux, zero schema boilerplate, easy to export and back up.
- Whole-file writes: fine at this size. Revisit (SwiftData or SQLite) when the file passes ~1 MB or sync is added; the repository protocol keeps features unaffected.

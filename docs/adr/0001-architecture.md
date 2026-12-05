# ADR 0001: App architecture

Date: 2026-12-03 · Status: accepted

## Context

Koelife v1 is a single-user, offline-first iPhone app with a small domain (reset session, commitments, check-ins, a coach thread, a path). Cloud Claude sessions run on Linux and must be able to test the logic.

## Decision

- **Two local packages.** `KoelifeCore` (Core, Persistence, AgentKit) has no UI imports and builds on Linux and macOS. `KoelifeKit` (DesignSystem, LifeKit, Feature*) is iOS 26 only.
- **One value-type state.** `LifeState` is a `Codable` struct. All domain rules are pure static functions over `inout LifeState` (`ResetFlow`, `Agenda`, `CoachEngine`, `PathPlanner`, `NotificationPlanner`), so they are trivial to test.
- **One store.** `LifeStore` (`@Observable @MainActor`) owns the state, exposes intents, saves (debounced 0.4 s) and replans notifications after each change. Features get the store; they never touch the repository, the model or notifications directly. This replaces the per-feature `FooModel` rule for v1 because every feature edits the same document; a feature gets its own model when it grows local state worth testing.
- **Coach is deterministic first.** Briefings, check-ins, nudges and replies come from rules, not an LLM, so they're instant, private and testable. Apple Foundation Models only drafts (plan, capture, path) behind `LanguageModelProvider`, with timeouts and non-AI fallbacks.
- **Composition root** in `App/KoelifeApp.swift`; `-ui-testing -seed-state <id>` swaps in in-memory fakes via `StateSeeder`.

## Consequences

Simple, testable and fast for v1. If the state grows large (years of history), split history out of the document (see ADR 0002).

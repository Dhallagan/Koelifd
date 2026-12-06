---
name: sim-testers
description: Run simulated user testers against the Koelife app — persona-driven agents that use the app in the iOS Simulator like real people (first-timer, busy parent, VoiceOver user, large text, privacy skeptic, chaos) and report friction, confusion and bugs with evidence. Use before a release, after a major feature, or when asked how real users would experience a flow.
argument-hint: "[flow or feature] [persona IDs or 'all']"
---

# Simulated testers

Scripted tests check what we expect. Simulated testers find what we didn't: confusion, dead ends, copy that doesn't land, and states we never mapped.

## Setup

- macOS with the app built (`scripts/sim doctor`). Each tester needs its own simulator so they can run in parallel: clone with `xcrun simctl clone "$SIM" "Koelife-<persona>"` and set `SIM` per tester.
- Personas come from `docs/verification/personas.md`. Pick the ones that matter for the flow (default: first-timer, busy-parent, voiceover, privacy-skeptic, chaos).

## Run

Launch one `sim-tester` subagent per persona, in parallel. Give each:
- the persona row and a realistic goal ("You just read about the one-day reset and want to try it before work"),
- the starting state (`fresh install` or a state ID),
- a budget (e.g. 40 actions or 15 minutes),
- its simulator name.

The tester acts only through `scripts/sim` (snapshot, tap, type, screenshot, launch), thinks aloud in a log, and behaves as the persona would, including giving up.

## Report

Each tester returns: goal reached or not, where they hesitated or got lost, bugs (steps to reproduce from a state ID, evidence paths), accessibility problems, and new states it found that aren't in the map.

Then you:
1. De-duplicate across personas and rank by user impact.
2. Turn each confirmed bug into a failing test or a `/verify-app` check, and each unmapped state into a state-map entry.
3. Post a short summary with a contact sheet of the worst moments.

## Keep it honest

- Simulated users are a smoke detector, not a substitute for real people. When TestFlight feedback or analytics disagree with a persona, update the persona.
- A finding counts only with evidence (a screenshot or snapshot) and reproducible steps.

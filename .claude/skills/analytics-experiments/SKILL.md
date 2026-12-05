---
name: analytics-experiments
description: Plan privacy-respecting product analytics and experiments for a Koelife feature — the questions to answer, a minimal event plan with no personal content, local-first counters, feature flags and A/B variants with success metrics. Use when specifying or shipping a feature whose success we need to measure, or when adding a flag or experiment.
---

# Analytics and experiments

Principle: measure behaviour, never content. No event ever contains what the user wrote.

## Per feature

Add an **Analytics** section to the spec:
1. The question we're answering ("Do people finish the reset within 48 hours?").
2. The success metric and guardrails (e.g. completion ≥ 40 %, crash-free ≥ 99.5 %).
3. Events (max ~5 per feature): `reset_started`, `reset_phase_completed{phase}`, `reset_finished{duration_bucket}`, `lever_checked{streak_bucket}`. Snake case, enums and buckets only, no free text, no IDs that can identify a person.

## Implementation

- `Core` defines `protocol AnalyticsSink { func record(_ event: AnalyticsEvent) }` with a typed `AnalyticsEvent` enum, so events can't carry strings.
- Default sink: on-device counters (viewable in a debug screen). A remote sink is opt-in, aggregated, and needs an ADR plus a privacy-label update.
- Tests assert the right events fire (fake sink).

## Flags and experiments

- `FeatureFlags` in `Core`: compile-time defaults, overridable by launch arguments (`-flag reset.v2=on`) so every variant is seedable and verifiable.
- An experiment = flag + assignment (stable random per install) + metric + minimum sample + end date, written in the spec. Both variants get state-map entries.
- Remove the losing branch and the flag within one release of the decision.

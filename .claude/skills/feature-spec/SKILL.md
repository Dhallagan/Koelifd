---
name: feature-spec
description: Turn a feature idea for the Koelife iOS app into a written spec with user stories, testable acceptance criteria, states, and non-goals in docs/specs/. Use at the start of any new feature or significant change, before planning or coding.
argument-hint: "[feature idea]"
---

# Write a feature spec

Goal: a short, unambiguous spec that a planner and an engineer can work from without asking questions. Product thinking, not implementation.

## Steps

1. **Understand the idea.** Read `CLAUDE.md`, existing specs in `docs/specs/`, and any code the feature touches. If the idea is ambiguous in a way that changes the product (not just details), list the open questions at the top of the spec and pick a sensible default for each rather than stalling.
2. **Number it.** Next free number in `docs/specs/` (`0001`, `0002`, ...). Slug in kebab case: `docs/specs/0003-daily-focus.md`.
3. **Write the spec** using the template below. Keep it under ~2 pages.
4. **Self-check** against the checklist, then report the path and the open questions.

## Template

```markdown
# NNNN: <Feature name>

Status: Draft | Approved | Shipped
Owner: <name>   Date: <YYYY-MM-DD>

## Problem
Who is this for and what are they trying to do? Why now? (2-4 sentences)

## Outcome
What changes for the user when this ships. One measurable signal if possible.

## User stories
- As a <user>, I want <capability> so that <benefit>.

## Acceptance criteria
Numbered, each independently testable (Given / When / Then).
1. Given ..., when ..., then ...

## UX
- Entry points and navigation
- Screen states: empty, loading, loaded, error, offline
- Copy for key strings and errors
- Accessibility notes (VoiceOver order, Dynamic Type, reduced motion)

## Agent behaviour (if the feature uses AgentKit)
- What the agent may do on its own vs. what needs user confirmation
- Data sent to a model (minimum necessary) and on-device vs. remote
- Failure and fallback behaviour when the model is unavailable or wrong

## Data & privacy
New or changed models, what is persisted, retention, what leaves the device.

## Non-goals
What we are explicitly not doing in this iteration.

## Open questions
- Q: ... (default chosen: ...)
```

## Checklist

- [ ] Every acceptance criterion is observable and testable (no "should feel fast").
- [ ] Empty, loading, error and offline states are specified.
- [ ] Agent autonomy boundaries are explicit (nothing destructive or outward-facing without confirmation).
- [ ] Privacy section says what leaves the device.
- [ ] Non-goals keep the scope to something shippable in days, not weeks.

---
name: feature-plan
description: Turn an approved feature spec into a technical implementation plan for the Koelife SwiftUI app (modules, types, data flow, test plan, ordered tasks) in docs/plans/. Use after /feature-spec and before writing code, or when a change touches more than one module.
argument-hint: "[spec path or number]"
---

# Plan a feature

Goal: a plan concrete enough that implementation is mostly typing, and small enough to review in five minutes.

## Steps

1. Read the spec, its design doc in `docs/design/` (screens, components, states), `CLAUDE.md` (architecture rules), relevant ADRs in `docs/adr/`, and the code in the modules you will touch. Do not plan against code you have not opened.
2. Decide where each piece lives using the dependency rules in `CLAUDE.md`. If the feature needs a new module, a new dependency, or breaks a rule, write an ADR (`docs/adr/NNNN-<slug>.md`: Context, Decision, Consequences) and link it.
3. Write `docs/plans/NNNN-<slug>.md` with the same number as the spec, using the template.
4. Order tasks so each one compiles and has passing tests on its own (vertical slices, model and tests before view).

## Template

```markdown
# Plan NNNN: <Feature name>

Spec: docs/specs/NNNN-<slug>.md
Design: docs/design/NNNN-<slug>.md

## Approach
3-6 sentences: the shape of the solution and why.

## Module changes
| Module | New / changed types | Notes |
| --- | --- | --- |
| Core | `FocusItem` (struct, Sendable) | pure, Linux-safe |
| Persistence | `SwiftDataFocusRepository` | implements `FocusRepository` |
| FeatureToday | `TodayView`, `TodayModel` | @Observable @MainActor |

## Data flow
User intent → Model method → protocol dependency → state change → view. Note actor isolation for each hop.

## Interfaces
Key protocol and type signatures (Swift), no bodies.

## Test plan
Map every acceptance criterion to a test: `AC1 → TodayModelTests.loadsTodaysItems`.
Include unit (Swift Testing), integration (in-memory SwiftData), UI (XCUITest for the happy path), and snapshot/preview states.

## Tasks
1. [ ] Core types + tests
2. [ ] Repository + in-memory tests
3. [ ] Model + tests with fakes
4. [ ] View + previews for all states
5. [ ] Wire into App composition root
6. [ ] UI test for the critical path
7. [ ] Accessibility pass

## Risks
What could go wrong, and how we will know.
```

## Rules of thumb

- Prefer extending an existing module over creating a new one.
- Every external dependency (repository, clock, model provider, notifications) is a protocol with a fake for tests.
- Inject `Clock`/`Date` providers; never call `Date()` inside logic you want to test.
- If a task is bigger than ~300 lines of change, split it.

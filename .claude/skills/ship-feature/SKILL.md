---
name: ship-feature
description: Run the full Koelife software-factory pipeline for one feature (spec, plan, implement, test, review, accessibility, PR) by delegating each station to its subagent. Use when the user asks to build a feature end to end.
disable-model-invocation: true
argument-hint: "[feature idea or spec path]"
---

# Ship a feature through the factory

You are the foreman. Delegate each station to its subagent, check its output against the gate, and only move on when the gate passes. Keep the user informed with one line per station.

Feature: $ARGUMENTS

## Stations

| # | Station | Delegate to | Gate before moving on |
| --- | --- | --- | --- |
| 0 | Setup | you | On a feature branch `feature/<slug>`. If `project.yml` is missing, run `/ios-scaffold` first. |
| 1 | Spec | `product-spec-writer` (`/feature-spec`) | Spec file exists, acceptance criteria are testable, open questions have defaults. If an open question changes the product, ask the user once and continue with the default. |
| 1b | Design | `ui-designer` (`/ui-design`; `/ui-arena` for new or contested screens) | Design doc covers every AC and state, uses only DesignSystem tokens, passes the ui-design checklist. |
| 2 | Plan | `ios-architect` (`/feature-plan`) | Plan maps every acceptance criterion to a test; tasks are ordered vertical slices; ADR written if architecture changed. |
| 3 | Build | `swiftui-engineer` (`/swiftui-feature`) | All plan tasks done, package builds, previews for every state. |
| 4 | Test | `ios-test-engineer` (`/ios-testing`) | Every AC has a passing test; full test run green (or Linux limits stated). |
| 4b | Verify | `qa-verifier` (`/verify-app`) | Every affected state driven with evidence; state map and seeder updated. |
| 5 | Review | `ios-code-reviewer` (`/ios-code-review`) and `ui-designer` (design review) | No blockers or should-fixes left. Send findings back to `swiftui-engineer` to fix, then re-review once. |
| 6 | Accessibility | `accessibility-auditor` (`/ios-accessibility`) | No VoiceOver blockers; Dynamic Type at accessibility sizes works. |
| 7 | PR | you | PR opened (see below). |

Run the code review, design review and accessibility audit in parallel when the build is done.

## Handoffs

Give each subagent: the spec, design and plan paths, the branch, what the previous station produced, and the gate it must meet. Ask it to report files changed, commands run with results, and anything it could not verify.

## The PR

Title: the feature name. Body:
- Summary (2-3 sentences) and links to the spec, design and plan
- Acceptance criteria checklist with the test that covers each
- Screenshots or preview names for each state, if a Mac was available
- Verification: commands run and results; what still needs a Mac or CI
- Review and accessibility notes: what was found and fixed

Stop at the PR. Releasing (`/testflight-release`) is a separate, approved step.

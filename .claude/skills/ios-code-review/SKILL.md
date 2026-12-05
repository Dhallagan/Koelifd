---
name: ios-code-review
description: Review a Koelife diff or PR against the project's Swift/SwiftUI architecture, concurrency, persistence, privacy, AgentKit, testing and accessibility rules, and report prioritized findings. Use before opening or merging a PR, or when asked to review Swift code.
argument-hint: "[PR number, branch, or blank for the current diff]"
---

# Review an iOS change

## Scope

- Current work: `git diff main...HEAD` plus uncommitted changes.
- A PR: `gh api repos/{owner}/{repo}/pulls/<n>/files` and the PR body (does it link a spec and plan?).

Read every changed file in full, plus the callers of anything whose signature changed. Read the linked spec and check the acceptance criteria are actually met.

## What to look for, in priority order

1. **Correctness:** logic errors, wrong state transitions, unhandled `throws`, missing cancellation, off-by-one in dates and time zones (use `Calendar` with the user's time zone, never 86 400-second days).
2. **Concurrency:** UI state mutated off the main actor, non-`Sendable` types crossing actors, `@unchecked Sendable`/`nonisolated(unsafe)` without justification, unstructured `Task {}` that can outlive its owner, retain cycles in closures stored on models.
3. **Data safety:** SwiftData model changed without a migration, data loss paths, deleting without confirmation, writes on the main context in tight loops.
4. **Privacy and security:** personal content logged or sent to a model unnecessarily, secrets or API keys in code or plist, missing `PrivacyInfo.xcprivacy` reasons, insecure storage of tokens (use Keychain).
5. **AgentKit:** agent can take destructive or outward-facing actions without user confirmation, no timeout or fallback, prompt injection from user content treated as instructions, concrete SDK imported into a feature.
6. **Architecture:** dependency direction violated, views calling repositories or networks, singletons, business logic in views, `Core` importing Apple UI frameworks.
7. **Tests:** each acceptance criterion covered; tests deterministic (no real time, network, or LLM); no skipped or weakened assertions.
8. **Accessibility & UI:** deviations from the design doc, missing labels, fixed font sizes, color-only meaning, missing previews for empty/error states, hard-coded strings not localized.
9. **Style (only if tools miss it):** naming, dead code, `print`, force unwraps, overly long views.

## How to report

- Lead with a verdict: **Approve**, **Approve with nits**, or **Changes requested**.
- Then findings, most severe first. Each: `path:line`, what is wrong, a concrete failure scenario (inputs → wrong outcome), and the suggested fix.
- Severity: **blocker** (bug, data loss, privacy, crash), **should-fix** (architecture, missing tests, a11y), **nit**.
- Only report what you verified by reading the code. If unsure, say "possible" and what would confirm it.
- Don't restate what the code does, and don't pad with praise.

If you were asked to fix as well as review, fix blockers and should-fixes, re-run tests, and list what you changed.

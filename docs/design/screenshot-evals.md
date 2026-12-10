# Screenshot evals: design, function, wordiness

A standing rule from Dylan (2026-12-10): **every UI change is judged from screenshots before anyone sees it, and wordiness is stripped back.** Passing tests is not enough; a build that "works" but reads like a wall of text fails.

## When

Before showing Dylan a screen, before any install on a device, and in every PR that changes UI or Koe's copy.

## How

1. Screenshot every affected tab or state in **dark and light mode**, on the **smallest supported iPhone** (iPhone 12 Pro / 390 pt) and the current one, with **two data sets**:
   - the seeded sample data, and
   - **long, real-world data**: the `realistic.long` seed (paragraph-long to-do titles, goals and identity, a behind-autopilot record, no path), or a private copy of real data kept outside the repo.
2. Put each screenshot next to its design (`docs/design/...` art) and score the three parts below. Write the scores into the PR (or `docs/verification/evidence/<feature>/eval.md`).
3. Anything that fails gets fixed and re-shot. Only a full pass goes to Dylan.

## 1. Design (pass/fail per screen)

- Matches the design's layout, hierarchy, spacing, weights and margins (24 pt page margins on Path and Two Futures).
- Nothing clipped, overlapping or colliding (chart labels, chips, tab bar over content).
- Dark mode: no glaring white fills; filled controls use `Theme.Colors.selection`.
- The screen still looks designed with long data, an empty state and a behind or failing state.

## 2. Function (pass/fail per screen)

- Every control on the screen works and is reachable (nothing under the tab bar, keyboard or Dynamic Island).
- The primary action is obvious within a second.
- Works at accessibility text sizes (stacks, wraps; never pushes controls off screen).

## 3. Wordiness budget (hard limits)

| Text | Limit |
| --- | --- |
| Koe message (one bubble) | **1 sentence, ≤ 16 words** (a list of to-dos may add one short line each) |
| Koe question or nudge | ≤ 12 words, ending in the question |
| To-do title on screen | ≤ 6 words, **1 line** (`Commitment.shortTitle`) |
| Goal, jump or path name | ≤ 4 words (`ShortName.make`), never ending on "a", "the", "and"… |
| Chart and chip labels | ≤ 3 words |
| Screen subtitle | ≤ 6 words |
| Visible text per screen, above the fold | aim for ≤ 60 words |

Rules of thumb: cut the second sentence; cut "That's…", "Remember…", "Answer with…", explanations of buttons the user can see; never quote a paragraph back to the user (quotes are ≤ 5 words); prefer a chip to a sentence.

Agents (`Agents.swift`, `KoeContext.persona`, `server/lib/writer.ts`) are held to the same budget, and `CopyBudgetTests` in KoelifeCore checks Koe's templates with long inputs.

# 0006 screenshot evals (design, function, wordiness)

Run per `docs/design/screenshot-evals.md` on 2026-12-10 against `b672da6`.

**Setup:** iPhone 12 Pro simulator (390×844 pt, iOS 26.0), default text size plus one pass at the largest accessibility size. Dark and light mode. Tabs opened with the debug `-tab` argument.

**Data sets:**
- `futures.active` (sample)
- `realistic.long` (made-up long data)
- Dylan's own data, a private copy kept on the Mac. Only counts and pass/fail appear here; the screenshots are not in the repo except as `real-data-redacted.png` (every line of text covered and checked with text recognition).

**How words were counted:** text recognition on each screenshot, between the status bar and the tab pill. Koe's budget is also checked in code by `CopyBudgetTests` (209 core tests pass, and the full UI suite passes 13/13).

**Files:** `eval/<data set>/{dark,light}-{path,koe,futures}.png`, `eval/realistic.long/ax5-*.png`, `side-by-side.png` (sample: the mock, then dark and light), `eval/realistic-long-side-by-side.png` and `real-data-redacted.png`.

## Rounds

| Round | What failed | Fix |
| --- | --- | --- |
| 1 | Koe: a nudge and then a check-in saying the same thing, for each slipping to-do | The 3+ miss check-in is the nudge: one message with Done / Tomorrow / Drop (`ff3932b`) |
| 1 | Path: to-dos wrap to 2 lines with long data | Rows are one line; `rowTitle` cuts at a whole word, 6 words / ~32 characters (`ff3932b`, `b672da6`) |
| 1 | Two Futures: identity line read "You are…" | First person, like New you and Old you (`ff3932b`) |
| 1 | Two Futures: Old you cut mid-phrase with a full stop ("…the same weekly.") | Any "In N years," lead-in dropped; a cut with no clause break ends in "…" (`ff3932b`) |
| 1 | Path chart: "Left <date>" and "Autopilot" crossed by the lines | Labels moved off the lines (`b672da6`) |
| 1 | Path: goal name cut off ("Launch a paid…") | 156 pt for the name (`b672da6`) |
| 2 | Path: a long to-do cut mid-word by the layout ("…viewings fo…") | `rowTitle` (`b672da6`) |
| 3 | Path at the largest text size: day "30" wrapped to "3 / 0" | Week strip stops growing at the first accessibility size; long press shows it large (`b672da6`) |
| Code | `CopyBudgetTests`: 28 Koe lines over 16 words with long inputs (quotes, notifications, drift, shrink, boss, interrupts) | All trimmed (`627ac58`) |

## Final scores (round 4)

D = design, F = function, W = wordiness (screen words; Koe also checks each bubble against 16 words).

| Data | Mode | Path | Koe | Two Futures |
| --- | --- | --- | --- | --- |
| futures.active | dark | D ✓ F ✓ W 66 ~ | D ✓ F ✓ W 60 ✓ | D ✓ F ✓ W 75 ✗¹ |
| futures.active | light | D ✓ F ✓ W 67 ~ | D ✓ F ✓ W 60 ✓ | D ✓ F ✓ W 75 ✗¹ |
| realistic.long | dark | D ✓ F ✓ W 66 ~ | D ✓ F ✓ W 80 ✗² | D ✓ F ✓ W 49 ✓ |
| realistic.long | light | D ✓ F ✓ W 65 ~ | D ✓ F ✓ W 80 ✗² | D ✓ F ✓ W 50 ✓ |
| Dylan's data | dark | D ✓ F ✓ W 70 ~ | D ✓ F ✓ W 81 ✗² | D ✓ F ✓ W 49 ✓ |
| Dylan's data | light | D ✓ F ✓ W 65 ~ | D ✓ F ✓ W 81 ✗² | D ✓ F ✓ W 48 ✓ |
| realistic.long | light, largest text size | D ✓ F ✓ | D ~³ F ✓ | D ✓ F ✓ |

✓ pass · ~ within about 10 of the target · ✗ fail

1. The "Your Path" section (about 16 words) isn't in the mock. Removing it is a product decision.
2. Only messages saved **before** the copy cut are over budget. The `realistic.long` seed saves one on purpose (an old 27-word morning message, cut off at 4 lines). Dylan's thread has two: a 27-word check-in and a 17-word morning message. Every message Koe writes now is within 16 words (`CopyBudgetTests`). Rewriting saved messages would change Dylan's history, so it's a product decision.
3. At the largest size, Koe's header stacks and takes about a third of the screen, and "Two Futures" in the pill shows as "Two Fut…" (the large content viewer shows it in full). Everything stays reachable.

Path's word count is mostly the week strip (14 letters and numbers), the chart labels and three one-line to-dos. The mock's Path is about as dense.

## Needs a product decision

- Rewrite or shorten Koe messages saved before the copy cut, or leave history as written.
- Keep or drop "Your Path" on Two Futures (not in the mock).
- At accessibility sizes, a shorter tab label for Two Futures (for example "Futures").

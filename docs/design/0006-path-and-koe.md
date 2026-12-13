# 0006 · Path, Koe, Two Futures

Three tabs instead of a chat with everything in it. Mock: `art/0006-path-and-koe.png`.

## Why

The thread was carrying the boss fight, streaks, progress and settings. Dylan wanted progress visible on its own screen, a calendar of to-dos by day, and a view of how far you've moved off your old path, while keeping the written Two Futures (what you're working toward) private, with no share card.

## Path (tab 1)

1. **Your path**, then the drift headline: "N pts off autopilot" and "On track N of 7 days".
2. **Drift chart.** Autopilot is the flat dashed line at zero. Your line leaves it on the day you started (the reset, or your first commitment). Kept = +1, slipped (Tomorrow, or a day that passed with it open) = −1, Drop = 0. Slip days are red dots. A dotted line continues 3 weeks at your two-week pace.
3. **Week strip**, Monday to Sunday, paged with chevrons. Each day has a dot: a pie of what was kept, red for a slip, an empty ring ahead. Tap a day for its to-dos: today is checkable, past days show what happened, future days show what's due.
4. **Goals**: the boss fight (days with a quest done out of days so far; days left in red) and the year goal (jumps made on your path).
5. **Your Path** project row, unchanged.

## Two Futures (tab 3)

What you're working toward: the old-you/new-you map (`TwoPathsSection`), "New you" (vision, identity) and "Old you" (refused life) as one short line each, and "Your words", the reset answers folded away. No share card.

## Koe (tab 2, opens first)

- A plain header, not the system bar: orb, "Koe", status ("Back at 6:00 PM", "Thinking", "Watching"). No Waiting tile in the thread.
- Drift score top left; tap opens Path.
- Tapping the orb and name opens one menu that replaces four toolbar icons; no ••• button.
- "What should I do now?" above the composer: Koe answers in one line with the open thing for today (boss quest, then overdue, then soonest).

## Copy

Short. One line per idea, no explainer paragraphs on either screen.

## Revisions after the first device build

- Tabs: an icon-only floating pill replaces the system tab bar (Dylan: no words): a path curve for Path, a speech bubble for Koe, a branch for Two Futures; selected in solid ink and filled. Names stay for VoiceOver and the long-press large content viewer. Ids `tab.path`, `tab.koe`, `tab.futures`.
- Koe: only the latest open check-in for each to-do carries Done / Tomorrow / Drop chips; older open asks read as plain Koe messages and are answered on Path.
- Real data: to-do titles clamp to 2 lines, agents are asked for titles under 6 words, and messages use a short title (`Commitment.shortTitle`). Koe's long messages fold to 7 lines; tap to read the rest. Nudges have no loose "Drop it" row. The "Go deeper" card shows on the first day only.
- Behind autopilot: the score label sits under the dot, start labels move above the line, and the dotted new line still rises to the destination.
- No path yet: Two Futures shows a sketch of the two lines with "Map my path" on it, instead of a mostly empty page. New you and Old you are shown without quote marks, since they can be Koe's summary.
- Margins 24 pt on Path and Two Futures, titles in Title bold, charts 150 pt (Path) and 170 pt (Two Futures), heavy ink checkboxes, medium to-do titles.
- Dark mode: filled controls (selected tab, Done chip, selected day, horizon pill, Map my path, mic and send, your bubbles) use `Theme.Colors.selection`, a raised gray in dark mode instead of full white, with `onSelection` text.
- Goal and jump names use their first clause, then whole words up to 24 (20 on the map). New you and Old you read in first person (`Voice.firstPerson`), since Koe may have stored them as "You want…". The slip label only shows when it's clear of the start and today labels.

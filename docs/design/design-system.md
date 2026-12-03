# Koelife design system: after Things 3

Lives in `Packages/KoelifeKit/Sources/DesignSystem/Theme.swift`. Feature code uses these tokens and components, never raw values. Change this doc and the code together.

Decided 2026-12-03 by Dylan: "Design it after Things 3." This replaces the earlier serif/cream/gold look (read as an AI trope) and the "Flight Plan" interim. We follow Things 3's design language in spirit: its conventions (checkboxes, blue headings, progress pies, notes, a floating plus). We don't copy its brand, icons, artwork or names. Reference: [Things 3 on the App Store](https://apps.apple.com/us/app/things-3/id904237743), [culturedcode.com/things](https://culturedcode.com/things/). Renders: `koelife-v3-things.png` in the project library.

## Principles

1. **Calm white space.** System background, generous margins (24 pt), no cards except an open to-do.
2. **Everything you said you'd do is a to-do.** Commitments, reset steps, path jumps and plan lines all render as checkbox rows. Kept = checked. Dropped = × with strikethrough (Things' "cancelled").
3. **One blue.** Blue means "yours to act on": checkboxes, headings, links, Magic Plus, progress pies. Other colors are small icon accents with fixed meanings.
4. **Headings, not panels.** Sections are blue headings with a hairline underneath. Notes (gray) hold the user's own words.
5. **Progress as pies.** The week, each day, the path and the plan use the Things-style project pie.

## Color (`Theme.Colors`)

| Token | Light | Dark | Meaning |
|---|---|---|---|
| `ground` | systemBackground | systemBackground | Screens |
| `card` | #FFFFFF | #1C1C1E | Open to-do card |
| `well` | #F4F4F6 | #1C1C1E | Tags, coach bubbles, share sheet ground |
| `accent` | #1A7CF2 | #4A9BFF | Checkboxes, headings, plus, pies, links, your messages |
| `star` | #F2B705 | #FFCC1A | Today / the life you're building / identity |
| `deadline` | #E5484D | #FF6369 | Due dates and overdue flags only (never "failure") |
| `someday` | #A08C5B | #C9B57F | Moved to tomorrow |
| `evening` | #5B6BD8 | #8A97FF | Evening, the life you refuse (moon) |
| `logbook` | #3FA84E | #5BD06B | Reserved for history views |
| `checkboxStroke` | #C7C7CC | #5A5A5E | Empty boxes, empty day pies |

## Type (SF Pro, Dynamic Type)

| Token | Style | Use |
|---|---|---|
| `.listTitle` | title, bold | Screen title, next to a colored icon (`ListTitle`) |
| `.heading` | subheadline semibold, accent | `ListHeading` with a hairline |
| `.row` | body | To-do titles |
| `.notes` | callout, secondary | Notes and the user's words |
| `.meta` | footnote, secondary | Counts, times |
| `.question` | title2 bold | Reset and interrupt questions |

## Shape and space

Spacing xs 4, s 8, m 12, l 16, xl 24, xxl 32. Radius: checkbox 5, tag 6, card 12, bubble 18. Open cards have a soft shadow (black 8%, radius 10, y 3) plus a 0.5 pt hairline. Hit targets ≥ 44 pt (the checkbox sits in a 36 × 36 tap area inside a 44 pt row).

## Components

| Component | Notes |
|---|---|
| `Checkbox(.open / .done / .cancelled)` | Rounded square; blue fill + check; × for dropped |
| `TodoRow(title, state, toggle:, meta:)` | The workhorse row; meta holds `Tag`s or notes |
| `Tag(text, symbol:, color:)` | Small gray capsule: schedule, time, "Tomorrow", "Due Fri" |
| `ProgressPie(progress, color:, size:)` | Outline circle filling clockwise |
| `ListTitle(title, symbol:, color:)` | "★ Two Futures" |
| `ListHeading(title) { trailing }` | Blue heading + hairline, optional trailing count |
| `OpenCard { … }` | Raised white card for the current check-in or jump |
| `MagicPlus(label) { … }` | Floating blue circle (glass prominent) bottom-trailing |
| `InlineBanner` | Save failed + Retry |

## Liquid Glass

System bars, tab bar, sheets, the coach input bar, Magic Plus and the one primary button per screen (`.glassProminent`, accent tint). Content stays opaque.

## Iconography

SF Symbols. Tabs: Koe `bubble.left.and.bubble.right`, Two Futures `star`. Accents: `star.fill` (vision, Today), `moon.fill` (refused life, evening), `flag.fill` (due), `calendar` (tomorrow), `bell` (check-in time), `repeat` (habit), `sparkles` (AI help only).

## Motion and haptics

`.snappy` for state changes, `.smooth` for pies. Checking a box: success haptic; Tomorrow: selection; Drop: none. Nothing auto-advances.

## Avoid

Serif headlines, cream backgrounds, gold accents, uppercase tracked labels, full-bleed color panels, gradients, glass on content, red for failure.

# Koelife design system: Things 3 structure, stone and ink

Lives in `Packages/KoelifeKit/Sources/DesignSystem/Theme.swift`. Feature code uses these tokens and components, never raw values. Change this doc and the code together.

Decided 2026-12-03 by Dylan: "Design it after Things 3." This replaces the earlier serif/cream/gold look (read as an AI trope) and the "Flight Plan" interim. We follow Things 3's design language in spirit: its conventions (checkboxes, blue headings, progress pies, notes, a floating plus). We don't copy its brand, icons, artwork or names. Reference: [Things 3 on the App Store](https://apps.apple.com/us/app/things-3/id904237743), [culturedcode.com/things](https://culturedcode.com/things/). Renders: `koelife-v3-things.png` in the project library.

Updated 2026-12-04 by Dylan ("Ok do it", after a review of Ben Louis's UI posts): keep the Things structure, but move from system blue on white to stone paper and ink, give Koe animated status tiles instead of typing dots, and make the check-in card swipeable (right: done, left: it moves itself to tomorrow). Renders: `koelife-v4-stone-ink.png`.

## Principles

1. **Stone paper.** A warm gray ground (#ECEAE6), not white and not cream, generous margins (24 pt), no cards except an open to-do.
2. **Everything you said you'd do is a to-do.** Commitments, reset steps, path jumps and plan lines all render as checkbox rows. Kept = checked. Dropped = × with strikethrough (Things' "cancelled").
3. **Ink, and one color.** Ink means "yours to act on": checkboxes, headings, links, Magic Plus, progress pies, your messages. The only color is red for deadlines.
4. **Headings, not panels.** Sections are ink headings with a hairline underneath. Notes (gray) hold the user's own words.
6. **Koe shows what it is doing.** A dark squircle tile with its own small animation (Reading, Planning, Writing, Checking, Waiting) replaces typing dots and sparkles.
5. **Progress as pies.** The week, each day, the path and the plan use the Things-style project pie.

## Color (`Theme.Colors`)

| Token | Light | Dark | Meaning |
|---|---|---|---|
| `ground` | #ECEAE6 | #0E0E0F | Screens (stone paper) |
| `card` | #FBFAF8 | #1C1C1E | Open to-do card, coach bubbles, share card |
| `well` | #E2DFDA | #242426 | Tags, swipe reveal |
| `accent` | #1B1B1D | #F2F0EC | Ink: checkboxes, headings, plus, pies, links, your messages |
| `star` | ink | ink | Today / the life you're building / identity |
| `deadline` | #D8433B | #FF6A5F | Due dates and overdue flags only (never "failure"); the only color |
| `someday` / `evening` | #76716A | #A19C95 | Moved to tomorrow; the life you refuse |
| `tile` | #1C1C1E | #2A2A2D | Koe's status tiles, dark in both modes |
| `checkboxStroke` | #B9B5AE | #5A5A5E | Empty boxes, empty day pies, future pager dots |

## Type (SF Pro, Dynamic Type)

| Token | Style | Use |
|---|---|---|
| `.listTitle` | title, bold | Screen title, next to a colored icon (`ListTitle`) |
| `.heading` | subheadline semibold, ink | `ListHeading` with a hairline |
| `.row` | body | To-do titles |
| `.notes` | callout, secondary | Notes and the user's words |
| `.meta` | footnote, secondary | Counts, times |
| `.question` | title2 bold | Reset and interrupt questions |

## Shape and space

Spacing xs 4, s 8, m 12, l 16, xl 24, xxl 32. Radius: checkbox 5, tag 6, card 12, bubble 18, status tile 30% of its size (continuous). Open cards have a soft shadow (black 8%, radius 10, y 3) plus a 0.5 pt hairline. Hit targets ≥ 44 pt (the checkbox sits in a 36 × 36 tap area inside a 44 pt row).

## Components

| Component | Notes |
|---|---|
| `Checkbox(.open / .done / .cancelled)` | Rounded square; ink fill + check; × for dropped |
| `TodoRow(title, state, toggle:, meta:)` | The workhorse row; meta holds `Tag`s or notes |
| `Tag(text, symbol:, color:)` | Small gray capsule: schedule, time, "Tomorrow", "Due Fri" |
| `ProgressPie(progress, color:, size:)` | Outline circle filling clockwise |
| `ListTitle(title, symbol:, color:)` | "★ Two Futures" |
| `ListHeading(title) { trailing }` | Ink heading + hairline, optional trailing count |
| `OpenCard { … }` | Raised card for the current check-in or jump |
| `StatusTile(activity)` / `StatusRow(activity)` | Dark squircle with a Canvas micro-animation; the row adds label + caption ("Waiting · Back at 6:00 PM"). Still frame under Reduce Motion |
| `DictateButton(text:, id:)` / `LevelBars(level)` | VoiceInput: talk into any field; five bars following the mic |
| `DotPager(index, count)` | Where you are in the morning questions |
| `MagicPlus(label) { … }` | Floating ink circle (glass prominent) bottom-trailing |
| `InlineBanner` | Save failed + Retry |

## Liquid Glass

System bars, tab bar, sheets, the coach input bar, Magic Plus and the one primary button per screen (`.glassProminent`, accent tint). Content stays opaque.

## Voice

Voice is a first-class way in (spec 0002). The coach input shows an ink mic whenever the field is empty; typing swaps it for Send. The brain dump is a full-screen stone page: Listening tile + timer, the transcript in title3 (settled ink, forming gray), "If you're stuck" prompts, and a 76 pt ink stop button whose halo follows the mic level. In the thread a dump is an ink "Brain dump · m:ss" block folded to four lines. Fields that take writing get a `DictateButton` ("Talk instead" capsule in `well`; ink with live `LevelBars` while listening).

## Icon and art

App icon "The jump": an original engraved well of fine burin lines with you diving in head first, an engraved figure with arms past the head (Dylan asked for "the jump man", inspired by the reference image, 2026-12-05; it replaced the bead). Light and dark variants are in `AppIcon.appiconset`, rendered by `vortex.js` with `figure: [0.31, 0.31, 0.44, 0.72]` on `cx 0.6, cy 0.6, squash 0.72, core 0.21, lines 900, turns 1.2, light -2.4, stars 140`. The reset intro uses the same engraving as a hero (`ResetHero`). Both are drawn by `docs/design/art/vortex.js`, so they can be redrawn at any size. Inspired by, not copied from, the engraved header on Ben Louis's X profile; that image is not licensed for reuse.

## Iconography

SF Symbols. Tabs: Koe `bubble.left.and.bubble.right`, Two Futures `star`. Accents: `star.fill` (vision, Today), `moon.fill` (refused life, evening), `flag.fill` (due), `calendar` (tomorrow), `bell` (check-in time), `repeat` (habit), `sparkles` (AI help only).

## Motion and haptics

`.snappy` for state changes, `.smooth` for pies. Status tiles loop at 30 fps via `TimelineView` and hold still under Reduce Motion. Check-in card: drag tilts it slightly; past 96 pt the reveal turns ink with a light impact; release right = Done, left = the card slides out and lands as a row tagged "Tomorrow, 9:05 AM". Checking a box: success haptic; Tomorrow: selection; Drop: none. Nothing auto-advances.

## Avoid

Serif headlines, cream or beige backgrounds, gold accents, system blue, typing dots, sparkle icons for "AI", uppercase tracked labels, full-bleed color panels, gradients, glass on content, red for failure.

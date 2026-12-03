# Koelife design system: "Flight Plan"

Lives in `Packages/KoelifeKit/Sources/DesignSystem/Theme.swift`. Feature code uses these tokens, never raw values. Change this doc and the code together.

Chosen 2026-12-03 after Dylan said the first look (serif on cream, ink, gold accent, uppercase eyebrows) read as an AI trope. References, emulated in spirit only (no logos, names or artwork): [Flighty](https://apps.apple.com/us/app/flighty-live-flight-tracker/id1358823008) for information design and the route, [Things 3](https://apps.apple.com/us/app/things-3/id904237743) for calm native lists, [Gentler Streak](https://apps.apple.com/us/app/gentler-streak-workout-tracker/id1576857102) for the no-guilt tone, [iA Writer](https://apps.apple.com/us/app/ia-writer-markdown-editor/id775737172) for the writing screens. Runner-up: pure Things 3 (rejected: no ownable share card or path). Renders: `/mnt/project-files/ios-factory/screens/koelife-v2-flightplan.png` in the project library.

## Principles

1. **Native ground.** System backgrounds, SF Pro, follows Light/Dark. It should look like a well-built iPhone app, not a poster.
2. **Color is status, never decoration.** Signal green = kept / toward. Amber = moved. Gray = dropped / the life you refuse. No red, no gradients.
3. **Two kinds of hero.** Numbers carry progress (big, bold, monospaced digits). The user's own words carry meaning (large SF Pro, primary color, no serif, no italics, no quote marks).
4. **Rows over cards.** Lists and inset-grouped sections. Cards only for a check-in and the current jump.
5. **The route.** Your Path is a route with legs; today's commitments read like a departures board, one line each with a status at the trailing edge.

## Color (`Theme.Colors`, light / dark)

| Token | Light | Dark | Use |
|---|---|---|---|
| `ground` | systemBackground | systemBackground | Thread, reset |
| `groundGrouped` | systemGroupedBackground | same | Two Futures, forms |
| `surface` | secondarySystemGroupedBackground | same | Rows, cards |
| `surfaceRaised` | #F2F2F7 | #2C2C2E | Answer fields |
| `signal` | #007A4D (5.4:1; #005C3A at high contrast) | #2EE08A | Kept, toward, tint, progress, primary action |
| `onSignal` / `signalTint` | #FFFFFF / #E3F5EC | #0B0B0C / #0F2A1D | Text on signal; Done chip, Kept pill |
| `moved` / `movedTint` | #A35C00 / #FFF3E0 | #FFB340 / #2E2210 | Tomorrow, Moved |
| `away` / `awayTint` | #6C6C70 (#48484A HC) / systemFill | #8E8E93 / systemFill | Dropped, refused life |
| `userBubble` / `onUserBubble` | #1C1C1E / white | #E5E5EA / #0B0B0C | Your messages (monochrome on purpose) |
| `coachBubble` / `onCoachBubble` | #F2F2F7 / label | #1C1C1E / label | Koe's messages |
| `shareGround` / `shareInk` | #2EE08A / #0B0B0C (fixed) | same | Share card only |

## Type (SF Pro only, Dynamic Type)

| Token | SwiftUI | Use |
|---|---|---|
| screen title | `navigationTitle` large title | Tab roots |
| `.question` | `.title.bold()` | Reset and interrupt questions, empty states |
| `.userWords` | `.title3` | Vision, anti-vision, identity shown back |
| row title | `.headline` | Commitments, jumps |
| `.label` / `SectionLabel` | `.subheadline` semibold, secondary, sentence case | Replaces uppercase eyebrows |
| big figure | 56 pt bold, `monospacedDigit`, `@ScaledMetric` | Needle % |
| `.figure` | `.title2.bold().monospacedDigit()` | Counts |
| `.index` | footnote, monospaced, medium | Jump numbers "01", times, dates only |

Mono is only for numerals. Never tracked uppercase (except the share card's date row).

## Shape and space

Spacing `xs 4, s 8, m 12, l 16, xl 24, xxl 32, xxxl 48`. Radius (continuous): chip capsule, bubble 20 with a 6-pt tail corner, card 22, field 12, day cell 6, share card 32. Hit targets ≥ 44 pt. No shadows on content; cards separate by tone and a 0.5-pt separator stroke.

## Iconography

SF Symbols, hierarchical. Tabs: `bubble.left.and.bubble.right` (Koe), `arrow.left.and.right` (Two Futures). Status glyphs always paired with a word (`StatusKind`): kept `checkmark.circle.fill`, moved `arrow.uturn.forward.circle`, dropped `minus.circle`, open `circle`. `sparkles` only marks AI help. No emoji, illustrations or mascot.

## Motion

`.snappy` for state changes, `.smooth(duration: 0.6)` for route progress and the needle. Check-in chips collapse into a status pill (`matchedGeometryEffect`); haptics Done = success, Tomorrow = selection, Drop = none. Numbers use `.contentTransition(.numericText())`. Reduce Motion falls back to cross-fades via the system. Nothing auto-advances.

## Liquid Glass

Only on system bars, the tab bar, sheets, the coach input bar (`GlassEffectContainer` with field and send button) and the one primary action per screen (`.buttonStyle(.glassProminent)`, tinted `signal` via `.tint`). Bubbles, cards, rows and the share card stay opaque.

## Components (`DesignSystem`)

| Component | Notes |
|---|---|
| `SectionLabel` | Sentence-case section label |
| `InlineBanner` | Save failed + Retry, amber tint |
| `StatusKind`, `StatusPill` | Glyph + word + tint for kept / moved / dropped / open |
| `WeekStrip` | 7 day cells M–S: toward (signal + check), away (gray), mixed (split), empty (outline); single-ink variant for the share card |

Feature components: `CheckInCard`, `Bubble`, `TrackingCard`, `FuturesBubble` (coach); `PoleRow`, `NeedleView`, `TodayVotes`, `RouteCard`, `RouteLine`, `JumpRow`, `ShareCard`, `TicketDivider` (futures).

## Tropes we removed (don't bring them back)

Serif display headlines · cream "paper" grounds · forced dark ink · muted gold accent · uppercase letter-spaced eyebrows · italics for emphasis · rounded white cards for everything · full-bleed colored panels · decorative glass on content · gradients, glows, blobs · iMessage-blue bubbles · red for failure.

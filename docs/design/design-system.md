# Koelife design system

Lives in `Packages/KoelifeKit/Sources/DesignSystem/Theme.swift`. Feature code references these tokens, never raw values (a few one-off panel shades in FuturesView are the known exception; promote them to tokens when reused). Change this doc and the code together.

## Personality

Two moods, on purpose. **Ink** (near-black) is the coach and the life you refuse: direct, quiet, like a text thread at night. **Paper** (warm cream) is the life you're building and your plan: like a good notebook. **Gold** is the only accent and always means "toward the life you want". The user's own words are the hero, set in a serif.

## Foundations

**Layers.** Content sits on opaque ink or paper. Navigation and controls float above it in Liquid Glass: system tab bar, toolbars, sheets, `.buttonStyle(.glassProminent)` for the one primary action per screen, and `.glassEffect` on the coach's input field. Never put glass on content.

**Color** (`Theme.Colors`)

| Token | Use | Value |
| --- | --- | --- |
| `ink` | Coach, reset morning, anti-vision ground | `#0F0F10` |
| `inkRaised` | Answer fields and cards on ink | `#26262A` |
| `paper` | Vision, plan, Path, Today | `#F5EFE2` |
| `paperInk` / `paperMuted` | Text on paper / labels on paper | `#2A2218` / `#8A6A3E` |
| `gold` | Accent: progress, primary actions on ink, vision votes, interrupt sheet | `#E8C27A` |
| `slate` | Votes for the refused life | `#3A352D` |
| `userBubble` / `coachBubble` | Chat bubbles | `#0A84FF` / `#26262A` |
| `done` | Done chip | `#30D158` |
| `textOnInk` / `mutedOnInk` | Text on ink | `#F2EFE8` / `#A8A397` |

The app runs in dark appearance (`UIUserInterfaceStyle = Dark`) because ink and paper are explicit. Text meets 4.5:1 on its ground. Color is never the only signal: votes also say "Voted for the life you want", and the needle has a percentage.

**Type.** Dynamic Type text styles only.

| Use | Style |
| --- | --- |
| Questions, headlines, identity, share card | `Font.display(style)` = New York serif (`.system(style, design: .serif)`) |
| Everything else | SF Pro text styles (`.body`, `.subheadline`, `.footnote`, `.caption`) |
| Section labels | `Eyebrow` (caption, semibold, tracked, uppercase) |

**Spacing** (`Theme.Spacing`): `xs 4`, `s 8`, `m 12`, `l 16`, `xl 24`, `xxl 32`. **Radius** (`Theme.Radius`): bubble 18, card 20; answer fields 16.

**Iconography.** SF Symbols only: `bubble.left.and.text.bubble.right` (Koe tab), `circle.lefthalf.filled` (Two Futures tab), `checklist`, `sparkles` (AI help), `point.topleft.down.to.point.bottomright.curvepath` (map path), `flag` / `flag.checkered` (destination).

**Motion.** System transitions and `.smooth` animations only; nothing auto-advances. Selection haptic on moving between morning questions.

## Components

| Component | Where | Notes |
| --- | --- | --- |
| `Eyebrow` | DesignSystem | Section label above titles |
| `InlineBanner` | DesignSystem | Save failed + Retry, at the top safe area |
| `FuturesBar` | DesignSystem | Gold vs slate vote bar with an accessibility value |
| `AnswerField` | FeatureReset | Growing multi-line field on `inkRaised` |
| `StepRow` | FeatureReset | Numbered step with done / current / upcoming |
| `Bubble`, `CheckInChips`, `TrackingCard`, `FuturesBubble` | FeatureCoach | Thread pieces |
| `PathTimeline`, `JumpRow` | FeatureFutures | Vertical line of jumps, current one on a white card |
| `ShareCard` | FeatureFutures | 360 × 450 ink card rendered with `ImageRenderer` |

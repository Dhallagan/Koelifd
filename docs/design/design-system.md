# Koelife design system

Lives in `Packages/KoelifeKit/Sources/DesignSystem`. Feature code references these tokens, never raw values. Change this doc and the code together.

## Personality

Calm, private, serious about change but never harsh. Like a good notebook. Lots of space, quiet color, strong type. The user's own words are the hero.

## Foundations

**Layers.** Content sits on plain, opaque surfaces. Navigation and controls float above it in Liquid Glass, provided by system bars, toolbars, tab bars and sheets. Custom glass is reserved for one primary floating action per screen.

**Color.** Semantic tokens only, each with light, dark and increased-contrast values in the asset catalog.

| Token | Use | Light / Dark (initial) |
| --- | --- | --- |
| `color.accent` | Primary actions, progress, selected states | Deep ember `#C2410C` / `#FB923C` |
| `color.surface.primary` | Screen background | system background |
| `color.surface.secondary` | Cards, grouped sections | secondary system grouped background |
| `color.text.primary` / `.secondary` | Body text / metadata | label / secondary label |
| `color.vision` | Vision and win-condition accents | Warm gold `#B45309` / `#FBBF24` |
| `color.antiVision` | Anti-vision accents (sparingly) | Slate `#475569` / `#94A3B8` |
| `color.success` / `.warning` / `.danger` | Status | system green / orange / red |

Text on any accent meets 4.5:1. Never use color alone for meaning.

**Type.** System font (SF Pro), Dynamic Type text styles only.

| Token | Style | Use |
| --- | --- | --- |
| `type.screenTitle` | `.largeTitle`, bold | Screen titles |
| `type.question` | `.title2`, semibold | Reflection prompts |
| `type.identity` | `.title3`, serif design (New York), italic | The user's identity statement |
| `type.body` | `.body` | Writing areas, content |
| `type.meta` | `.subheadline`, secondary | Progress, dates, hints |

**Spacing** (scaled with `@ScaledMetric` where it sits next to text): `xs 4`, `s 8`, `m 12`, `l 16`, `xl 24`, `xxl 32`. Screen margins use the system's readable content guides.

**Shape.** Use concentric corners (`ConcentricRectangle` / container-relative shapes) so cards nest neatly in the device corners. Card radius token `radius.card` for content cards that are not glass.

**Iconography.** SF Symbols only, matched to text weight, hierarchical rendering. Key symbols: `sunrise` (morning), `sun.max` (day), `moon.stars` (evening), `target` (1-year goal), `calendar` (project), `bolt` (lever), `shield` (constraint), `eye.slash` (anti-vision), `eye` (vision).

**Motion.** Prefer system transitions. Custom motion is short (≤ 0.35 s, spring) and has a cross-fade fallback under Reduce Motion. No auto-advancing screens.

## Components (planned)

| Component | Purpose | Variants |
| --- | --- | --- |
| `PromptView` | One question + growing text editor + autosave indicator | default, error |
| `PhaseProgressHeader` | "Morning · 3 of 11" with three phase symbols | morning, day, evening |
| `GameBoardCard` | Shows one board item (identity, goal, project, levers) | compact, expanded |
| `LeverRow` | A daily lever with check-off | unchecked, checked, disabled |
| `SuggestionCard` | Editable AI suggestion with Accept / Edit / Dismiss | loading, ready, failed |
| `InlineBanner` | Non-blocking error or info with an action | info, error |

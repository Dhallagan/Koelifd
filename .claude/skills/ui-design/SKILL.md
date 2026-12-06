---
name: ui-design
description: Design Koelife iOS screens before they are built — user flow, screen layouts, components, every state, motion, copy and accessibility — following Apple's Human Interface Guidelines, Liquid Glass and the app's DesignSystem tokens, written to docs/design/. Use after a feature spec and before planning, when changing the design system, or to review built UI against its design.
argument-hint: "[spec path or number]"
---

# Design a feature

Output: `docs/design/NNNN-<slug>.md`, same number as the spec. The engineer builds from this, and the architect plans from it, so leave nothing to guess.

## Principles (current as of iOS 26 / iOS 27)

1. **System first.** Use SwiftUI's standard containers and controls. They adopt Liquid Glass, Dynamic Type, dark mode and accessibility settings automatically. Don't add custom backgrounds to bars, toolbars, tab bars or sheets; they fight the system material and the scroll-edge effect.
2. **Content layer vs. control layer.** Liquid Glass is a functional layer for navigation and controls that floats above content. Content (journal text, the game board) sits on plain backgrounds. Never apply glass to content, never stack glass on glass, and use `.glassEffect()` on custom controls sparingly. Group nearby glass elements in a `GlassEffectContainer`, and use `.buttonStyle(.glass)` / `.glassProminent` for the primary floating action.
3. **Hierarchy through type and space, not chrome.** Large titles, text styles (`.largeTitle` to `.caption`), generous spacing, few dividers. Rounder, concentric shapes that follow the device corners.
4. **One primary action per screen.** Make it obvious and within thumb reach (bottom toolbar or a floating glass button).
5. **Every state is designed:** empty, loading, loaded, error, offline, plus first-run and "resume where you left off".
6. **Accessibility is part of the design:** largest accessibility text size (layouts reflow, nothing truncates important text), VoiceOver order and labels, Reduce Transparency (glass becomes opaque, so check contrast), Reduce Motion (cross-fade instead of morphing), Increase Contrast, 44×44 pt hit targets, and color is never the only signal.
7. **Icon and appearance:** the app icon is layered (made in Icon Composer) and has default, dark, clear and tinted variants. Don't rely on the `UIDesignRequiresCompatibility` opt-out; it's a temporary escape hatch.
8. **Voice:** short, warm, direct copy. Never shaming. All strings localizable.

Check the current HIG (developer.apple.com/design/human-interface-guidelines) and "Adopting Liquid Glass" when a new OS ships or you're unsure.

## Steps

1. Read the spec, `docs/design/design-system.md`, and earlier design docs.
2. **Flow:** list the screens and transitions (push, sheet, full-screen cover) as a short diagram or numbered list. Prefer push for drill-down, sheets for short tasks, full-screen cover only for immersive flows.
3. **Screens:** for each, write the template below. Use low-fi ASCII wireframes for layout. Name the SwiftUI building blocks.
4. **Components:** list new reusable components for `DesignSystem` with their API sketch and variants. Reuse before inventing.
5. **Tokens:** add any new semantic color, text style or spacing token to `design-system.md`. No raw hex or point values in feature designs.
6. **Motion:** describe transitions and the Reduce Motion fallback.
7. **Review against the checklist**, then hand off.
8. **Prototype on macOS when you can:** build the hardest screen as `#Preview`s in `DesignSystem` or the feature target, run it in the simulator, and save screenshots (light, dark, AX5 text) under `docs/design/assets/NNNN/`.

## Screen template

```markdown
### S2. <Screen name>
Purpose: one sentence.
Presentation: push | sheet (detents) | full-screen cover
Layout:
    ┌──────────────────────────┐
    │ Morning · 3 of 11        │  progress header (.subheadline, secondary)
    │                          │
    │ Describe an average      │  question (.title2, semibold)
    │ Tuesday five years…      │
    │ ┌──────────────────────┐ │
    │ │ TextEditor           │ │  grows; plain background
    │ └──────────────────────┘ │
    │      [ Back ] [ Next ]   │  bottom toolbar; Next = .glassProminent
    └──────────────────────────┘
SwiftUI: NavigationStack, ScrollView, TextEditor, .toolbar(.bottomBar)
States: empty | typing | saved | save failed (inline banner + retry)
Copy: title, buttons, empty and error text
Accessibility: VoiceOver order, labels, header traits, AX5 layout change
Tokens: color.surface.primary, spacing.l, type.question
```

## Checklist

- [ ] Every spec acceptance criterion has a screen or state that satisfies it.
- [ ] Standard components used wherever they fit; custom elements justified.
- [ ] Glass only on the control layer; no glass on content; no glass on glass.
- [ ] All states designed, including errors with a way out.
- [ ] Works at the largest accessibility text size, in dark mode, and with Reduce Transparency and Reduce Motion on.
- [ ] Only DesignSystem tokens referenced.
- [ ] Copy written, short, and kind.

## Reviewing built UI

Compare the running app or previews against the design doc and this checklist. Report differences as `file:line`, what is wrong, and the fix, ordered by user impact.

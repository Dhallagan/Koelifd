---
name: ui-arena
description: Explore the design space for a Koelife screen or component by building 3–4 genuinely different SwiftUI variants in parallel, rendering them side by side in light, dark and large text, scoring them against a rubric with an independent judge, and letting Dylan pick. Use for new or contested screens, before committing to a design, or when a UI feels "fine but generic".
argument-hint: "[screen or component, spec/design path]"
---

# UI arena

Don't commit to the first idea. Build a few real competitors, compare them on equal terms, keep the winner and the best ideas from the losers.

## 1. Frame the round

Write `docs/design/arena/<slug>.md` with: the screen's job (one sentence), the acceptance criteria it serves, constraints (HIG, Liquid Glass rules, DesignSystem tokens), and the rubric below.

## 2. Generate competitors (parallel)

Launch 3–4 `ui-designer` subagents at once, each with a different **thesis**, for example:
- *Quiet notebook*: maximum whitespace, type-led, almost no chrome.
- *Guided coach*: strong progress and encouragement, step-by-step.
- *Game board*: the user's commitments as visible pieces they build up.
- *System pure*: stock Form/List, zero custom components.

Each produces a SwiftUI variant in `Packages/KoelifeKit/Sources/DesignSystem/Arena/<Slug>/Variant<X>.swift` with `#Preview`s for loaded, empty, error, dark mode and `accessibility3`, plus a short note: thesis, who it's for, trade-off, weakness. Variants must differ in **structure** (layout, navigation, hierarchy), not just colour. Fixtures are shared so the comparison is fair.

## 3. Render side by side (macOS)

Run each preview in the simulator (or a snapshot test that renders each variant with `ImageRenderer`) and save PNGs to `build/evidence/arena/<slug>/`. Build one contact sheet per round: rows = variants, columns = light / dark / AX text / empty / error. Attach it to the thread. On Linux, deliver the code and the notes and say the renders are pending.

## 4. Judge

An `arena-judge` subagent (a different model from the designers, and blind to which designer wrote what) scores each variant 1–5 on the rubric with one line of evidence per score:

| Criterion | Question |
| --- | --- |
| Job clarity | Can a first-timer tell what to do in 3 seconds? |
| Calm | Does it feel like a private notebook, not a dashboard? |
| Native fit | Standard components, glass only on controls, respects HIG? |
| Accessibility | Works at AX5 text, VoiceOver order sensible, contrast ok? |
| States | Empty and error states feel designed, not bolted on? |
| Buildability | Plain SwiftUI, no fragile custom drawing, low code? |

## 5. Pick

Show Dylan the contact sheet, the scores and the judge's recommendation, and ask him to pick (or merge ideas). Record the decision in the arena file, update the feature's design doc, delete the losing variant code, and keep the winner's preview as the reference implementation.

Keep rounds cheap: 3 variants by default, 4 for a hero screen, never more than one round per screen without new information.

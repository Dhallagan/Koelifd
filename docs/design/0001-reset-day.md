# Design 0001: Reset day

Spec: docs/specs/0001-reset-day.md · Design system: docs/design/design-system.md

## Flow

```
Intro (3 pages, full-screen cover, first launch only)
  └─ "Start my reset" → Reset flow (NavigationStack inside full-screen cover)
       Morning:  M1…M11 PromptView screens (push)
       Day:      D1 Reminder setup → D2 Waiting / answer early → D3 Interrupt answer (sheet, also opened from notification)
       Evening:  E1 Blockers → E2 Compress → E3 Build your game (Form) → E4 Summary
  └─ Finish → Home (tab view; Today ships in 0002, until then the game board)
"Save and continue later" closes the cover at any point; Home shows a "Continue your reset" card.
```

Full-screen cover for the reset: it's an immersive writing ritual, so the tab bar is hidden and attention stays on the question.

## Screens

### I1–I3. Intro
Purpose: explain the reset in under 30 seconds and promise privacy.
Presentation: full-screen cover, paged `TabView` with page indicator.
Layout: large SF Symbol (sunrise / moon.stars / lock), `type.screenTitle`, two lines of `type.body`. Bottom: "Start my reset" (`.glassProminent`, on the last page), "Not now" (plain).
Copy: "One honest day." / "Write about the life you refuse to live, and the one you want. It takes a few focused hours, spread across the day." / "Everything stays on this iPhone."
Accessibility: page indicator replaced by "Page 2 of 3" for VoiceOver; Start button reachable from every page via the toolbar.

### M1–M11. Morning prompt (`PromptView`)
Purpose: answer one question honestly.
Layout:
```
┌──────────────────────────────┐
│ ✕               Save & exit  │  toolbar (system glass)
│ ☀︎ Morning · 3 of 11          │  PhaseProgressHeader (type.meta)
│                              │
│ Describe an average Tuesday  │  type.question
│ five years from now, if      │
│ nothing changes.             │
│                              │
│ ┌──────────────────────────┐ │  TextEditor, plain surface,
│ │                          │ │  grows with content
│ └──────────────────────────┘ │
│ Saved                        │  type.meta, autosave status
│        [Back]   [  Next  ]   │  bottom bar; Next = .glassProminent
└──────────────────────────────┘
```
SwiftUI: `ScrollView` + `TextEditor`, `.toolbar` top and `.bottomBar`, `.scrollDismissesKeyboard(.interactively)`.
States: empty (placeholder "Write freely. No one else will read this."), typing (autosave after 1 s idle), save failed (`InlineBanner` "Couldn't save. Your text is still here." + Retry), restored ("Welcome back" toast, cursor at end).
Rules: Next is enabled even when the answer is empty (honesty over completeness). Back keeps text.
Accessibility: the question is a header; progress is read as "Morning, question 3 of 11"; at AX sizes Back and Next stack vertically full-width.
Prompt groups: M1–M5 anti-vision (accent `color.antiVision`, symbol `eye.slash`), M6–M10 vision (`color.vision`, `eye`), M11 draft identity ("Finish this sentence: I am…").

### D1. Reminder setup
Purpose: choose today's interrupts (AC3, AC5).
Presentation: push. `Form` with Stepper "Questions today" (0–8, default 4), two `DatePicker`s for window (default 9:00 AM–6:00 PM), footer "We'll send a question at random times. The notification shows only the question, never your answers."
Primary: "Schedule reminders" → system permission prompt. If denied: inline note "Notifications are off. You can answer the questions here instead." and continue.

### D2. Waiting
Purpose: hold the day while life happens.
Layout: `PhaseProgressHeader` (day), large `sun.max`, "Next question around 1:40 PM", then a `List` of the 5 interrupt questions with answered checkmarks. Tapping a row opens D3. Bottom: "Start the evening" (enabled any time after the morning; secondary style before 5 PM, prominent after).
Empty: if 0 reminders, list is still shown with "Answer these whenever you notice yourself on autopilot."

### D3. Interrupt answer
Presentation: sheet, `.presentationDetents([.medium, .large])`, also the deep-link target from a notification.
Layout: question (`type.question`), `TextEditor`, "Save" in the toolbar. Saves into that day's interrupts.

### E1. Blockers
`PromptView` variant with a list editor: "What's in the way? Fears, habits, places, people." Add rows with return key.

### E2. Compress
`PromptView`: "In 1–3 sentences, who are you becoming and where are you going?" Below the editor, if AI help is available: a `SuggestionCard` trigger "Help me compress" (AC7, AC8). Hidden entirely when unavailable.

### E3. Build your game
Purpose: commit (AC6).
Presentation: push. `Form` sections, each with its SF Symbol:
- Identity (`person`): single text field, placeholder "I am…", shown in `type.identity`.
- 1-year goal (`target`), 1-month project (`calendar`): text fields.
- Daily levers (`bolt`): 3–5 rows, "Add lever" disabled at 5, footer shows "3 minimum".
- Constraints (`shield`, optional): rows.
AI suggestions appear as `SuggestionCard`s inline above each field with Accept / Edit / Dismiss. Nothing is saved until accepted.
Primary: "Finish" in the bottom bar, `.glassProminent`, disabled until required fields are valid; a footer explains what's missing (not color alone).

### E4. Summary
Purpose: celebrate and show the board (AC9).
Layout: `ScrollView` of `GameBoardCard`s on plain surfaces: identity (large, serif italic), anti-vision and vision excerpts (collapsed, "Show all"), goal, project, levers, constraints. Short spring scale-in of the identity card (cross-fade with Reduce Motion). Primary "Go to my game" → Home. Optional `ShareLink` is out of scope.

## Components introduced
`PromptView`, `PhaseProgressHeader`, `SuggestionCard`, `GameBoardCard`, `InlineBanner` (see design-system.md).

## Acceptance criteria coverage
AC1 → I3 Start → M1 · AC2 → PromptView autosave/restore · AC3, AC5 → D1 · AC4 → D3 deep link · AC6 → E3 validation · AC7, AC8 → E2/E3 SuggestionCard · AC9 → E4 → Home · AC10 → Home "Previous boards" (read-only list, minimal in this milestone).

## Open design questions
- Serif identity text (New York) feels journal-like; confirm with Dylan once screenshots exist.
- Accent ember vs. a cooler palette: revisit after the first simulator screenshots.

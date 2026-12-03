# 0001 · Koelife v1 design

Spec: [0001-koelife-v1](../specs/0001-koelife-v1.md) · Concept screens: https://claude.ai/artifact/5165KV6xYCYkhZ3v69hP7f (boards A, B, C are the visual reference)

## Structure

```
Not started ──▶ ResetView (intro → morning ×11 → day → evening ×3 → plan) ──▶ TabView
                                                                              ├─ Koe (coach thread) ─ sheet: Commitments
                                                                              └─ Two Futures ─ sheets: Share card, Path editor
```

Skipping the reset goes straight to the TabView with an empty thread.

## Screens

**Reset intro (ink).** Eyebrow "Your reset · Wednesday", serif "One honest day.", three `StepRow`s, "Everything stays on this iPhone." Primary glass button "Start my reset" (gold), text button "Skip, I already know my plan".

**Morning (ink → warmer ink for vision).** Progress bar (gold), eyebrow with the section ("The life you refuse" / "The life you want" / "Who you're becoming"), the question in serif title, `AnswerField`. Bottom: Back, and Next / "Finish the morning" as the glass primary.

**Day (ink).** "Catch your autopilot." Scheduling card (stepper 1–5, From, Until, "Schedule them"), then the five interrupt questions as rows (circle / check). Tapping one, or a notification, opens the **interrupt sheet**: full gold background, time eyebrow, serif question, translucent white answer field, "Save and get back to it". Bottom primary: "I'm ready for the evening" (or "Skip to the evening" with no answers).

**Evening (ink, then paper).** Blockers, then compression, as `WritingStep`s. Then **Your plan** on paper: a Form with "I am…" (serif italic), This year, This month, and up to 5 commitment lines ("Koelife will check in on"), with "Help me write it" (sparkles) when AI is available. "Start following up" is disabled with "Still needed: …" until ready.

**Koe (ink).** Inline title "Koe", Commitments toolbar button. Thread: coach bubbles left (`coachBubble`), user bubbles right (blue), timestamps after an hour gap, check-in chips Done (green) / Tomorrow / Drop under unanswered questions, a "Tracking" card with Undo after capture, nudges with "Drop it", and the Two Futures mini card that switches tabs. Input: glass capsule field "Tell Koe what you'll do…" (or "What got in the way?" when Koe asked), blue circular send button. Empty: centered serif "Tell Koe what you're going to do."

**Commitments sheet.** Today (with streak), Later, and Practices to add. Swipe to Drop.

**Two Futures.** Top: paper panel "The life you're building" (vision headline, identity in italic). Middle: dark band with the week needle and "71% toward". Below: ink panel "The life you refuse" (anti-vision headline, italic). Then on paper: **Your Path** and **Today** (white cards with Did it / Not today, or the vote result). Toolbar: Share today.

**Your Path.** Empty: white card with the question, an example ("I want to be an investor") and "Map my path". Filled: a timeline from "Today" (starting point) through numbered jumps to the flag (destination). Done jumps have a gold filled dot and strikethrough; the current jump sits on a white card with its first step ("Next: …") and "I made this jump"; later jumps are dimmed. Long-press a done jump to reopen. **Path editor** (sheet, Form): where you want to be (prefilled with the year goal), where you are today, "Map my jumps" (AI or template), then editable jumps (title, how you'll know, first step) with reorder and delete, Save.

**Share sheet.** The `ShareCard` preview (ink, serif "Today I voted for the writer.", vote bar, counts, "made with Koelife"), a gold glass "Share today" ShareLink, and "Only the card is shared."

## Accessibility

Every control has an identifier for UI tests. Bubbles read "Koe: …" / "You: …". The needle and vote bar expose values in words. Jumps expose a "Mark done" / "Not done yet" accessibility action. All text uses Dynamic Type; previews include accessibility sizes.

## Copy rules

Short, second person, no exclamation marks, no guilt. Koe asks, never scolds: "What's really in the way?" not "You failed again."

# 0001 · Koelife v1 design

Spec: [0001-koelife-v1](../specs/0001-koelife-v1.md) · Concept screens (flows only; visual style superseded by Flight Plan): https://claude.ai/artifact/5165KV6xYCYkhZ3v69hP7f

## Structure

```
Not started ──▶ ResetView (intro → morning ×11 → day → evening ×3 → plan) ──▶ TabView
                                                                              ├─ Koe (coach thread) ─ sheet: Commitments
                                                                              └─ Two Futures ─ sheets: Share card, Path editor
```

Skipping the reset goes straight to the TabView with an empty thread.

## Screens (Flight Plan style, see design-system.md; renders in the project library: koelife-v2-flightplan.png)

**Reset intro.** Plain ground. Large title "One honest day.", secondary body, three numbered rows (`01` Morning, `02` Autopilot checks, `03` Evening plan), "Everything stays on this iPhone." with a lock. Glass primary "Start my reset" (signal), text button "Skip, I already know my plan".

**Morning.** Plain ground, left-aligned. Thin signal progress bar, footnote "Morning · 3 of 11" (mono numbers), `SectionLabel` with the section ("The life you refuse" / "The life you want" / "Who you're becoming"), the question in `.question`, a growing field on `surfaceRaised`. Back, and Next / "Finish the morning" as the glass primary. No background color changes between sections.

**Day.** Inset-grouped list titled "Catch your autopilot": a section to schedule 1–5 checks (stepper, From, Until, Schedule them) or, once scheduled, the check times in mono; then the five questions as rows with an open / kept glyph. Tapping one, or a notification, opens the **interrupt sheet**: a plain system sheet (medium and large detents) with the time in large mono ("14:20"), "Autopilot check", the question, an answer field and "Save and get back to it". Swiping it away keeps a draft.

**Evening.** Blockers and compression as plain writing steps, then **Your plan**: a native Form with "I am…" (userWords size), This year, This month, and "Koelife will check in on" with numbered rows (up to 5) and "Add another". "Help me write it" (sparkles) is a toolbar button when AI is available. The footer names what's still needed; "Start following up" is the glass primary.

**Koe.** Inline title "Koe", Commitments toolbar button. Koe bubbles left in `coachBubble`, yours right in monochrome `userBubble`, both with a 6-pt tail corner and 78% max width. Timestamps "Today 18:00" after an hour gap. Check-ins are **cards**: title, schedule and time, Koe's question, and three 44-pt capsule chips: Done (signal tint), Tomorrow (amber tint), Drop (gray). After a tap they collapse into a status pill ("Kept · 12 days", "Moved to tomorrow", "Dropped"). At accessibility sizes the chips stack. "Tracking" card with Undo after capture; nudges with "Drop it"; a Two Futures summary card that switches tabs. Glass input capsule and send button.

**Commitments sheet.** Departures board: Today rows with a status glyph and a trailing status word ("Kept · 12d", "Moved", "Due 6:00 PM"), Later, and Practices with Add. Swipe to Drop.

**Two Futures.** Inset-grouped list. "The life you're building": signal pole bar, vision in userWords, identity below. Needle section: "71%" in big signal mono digits, "toward this week", and the week strip. "The life you refuse": gray pole bar, anti-vision in secondary. Then **Your Path** and **Today** ("Today · 1 of 4 kept"): rows with Kept / Not today, then a status pill ("Voted toward" / "Voted away"). Toolbar: Share today.

**Your Path.** Route card (Now → Destination, 2-pt line in signal up to the current dot, "Jump 2 of 5"), then the legs: mono number, title, "Made" in signal for done legs (secondary title), the current leg expanded with "You'll know when: …", "**Next step:** …" and the glass primary "I made this jump", later legs in tertiary, and the destination with a checkered flag. Long-press a made leg to reopen. Empty: `ContentUnavailableView` "Where do you want to be?" with "Map my path". **Path editor**: native Form (where you want to be, where you are today, Map my jumps, editable legs with reorder and delete, Save).

**Share card ("day pass").** 360 × 450, signal-green ground with ink text in both appearances: mono date row and "DAY 12", "Today I voted for the writer." in 34-pt bold, the week strip in ink (filled = toward), "3 of 4 kept" in mono, a dashed ticket divider with two notches, "made with Koelife". Sheet: the card, glass "Share today", "Only the card is shared."

## Accessibility

Every control has an identifier for UI tests. Bubbles read "Koe: …" / "You: …". The needle and vote bar expose values in words. Jumps expose a "Mark done" / "Not done yet" accessibility action. All text uses Dynamic Type; previews include accessibility sizes.

## Copy rules

Short, second person, no exclamation marks, no guilt. Koe asks, never scolds: "What's really in the way?" not "You failed again."

# 0001 · Koelife v1 design

Spec: [0001-koelife-v1](../specs/0001-koelife-v1.md) · Concept screens (flows only; visual style superseded by the Things 3-style system): https://claude.ai/artifact/5165KV6xYCYkhZ3v69hP7f

## Structure

```
Not started ──▶ ResetView (intro → morning ×11 → day → evening ×3 → plan) ──▶ TabView
                                                                              ├─ Koe (coach thread) ─ sheet: Commitments
                                                                              └─ Two Futures ─ sheets: Share card, Path editor
```

Skipping the reset goes straight to the TabView with an empty thread.

## Screens (after Things 3, see design-system.md; renders in the project library: koelife-v3-things.png)

**Reset intro.** "★ One honest day" title, gray notes, then a to-do list: heading "Today" (Morning; Answer a few autopilot checks) and "This evening" (Write your plan), each with a tag. "Your answers are stored only on this iPhone." Primary "Start my reset", link "Skip, I already know my plan".

**Morning.** "Morning" + a dot pager, an ink heading for the section ("The life you refuse" / "The life you want" / "Who you're becoming"), the question in bold, then a plain notes-style answer (no box). Back, and Next / "Finish the morning".

**Day.** "🔔 Autopilot checks" title with notes, a "When" heading (stepper, From, Until, Schedule them) or the scheduled times as tags, then "Questions" as to-dos: checked once answered, the answer as gray meta. Tapping one, or a notification, opens the interrupt sheet: bell + time, the question, a notes field, "Save and get back to it". Swiping away keeps a draft.

**Evening.** Two writing steps with an indigo pie ("Evening · 1 of 3"), then **Your plan** laid out like a new project: pie + title, "Help me write it" (sparkles), labelled fields with icons (★ I am…, red flag This year, calendar This month), then heading "Koe will check in on" with empty-checkbox rows and "+ New commitment". Footer names what's missing.

**Koe.** Chat with gray Koe bubbles and blue user bubbles. A check-in is an **open to-do card**: checkbox + title, Koe's question as the note, tags (due date in red, check-in time), then Done (blue) · Tomorrow (calendar, someday color) · Drop (gray). Tapping the checkbox is Done. Answered check-ins collapse into a plain row: checked + "12 days in a row", or "Tomorrow", or × "Dropped". "Added" card with Undo after capture.

**Two Futures.** "★ Two Futures" title. Headings: The life you're building (vision as text, identity with ☆), This week (40-pt pie, "71% toward", "10 kept · 4 moved", seven day pies M–S, dashed for no votes), The life you refuse (☾ gray notes), Your Path (project row: pie, destination, "Next: …", "1 of 5 jumps", chevron), Today (to-dos with time and due tags, a calendar button to move to tomorrow). Magic Plus opens "New commitment". Toolbar: Share today.

**Your Path (detail).** Like a Things project: pie + destination as title, "From: …" notes, heading "Jumps 1 of 5", done jumps checked, the current jump as an open card (note, first step as a checklist item, tags, "I made this jump"), later jumps dimmed, "Then you're there." Edit opens the path editor (native Form).

**Share card.** White card: ★ Day 12 and the date, "Today I voted for the writer." in bold, one checkbox per commitment (checked = kept), pie + "3 of 4 kept", hairline, "made with Koelife". No journal text.

## Accessibility

Every control has an identifier for UI tests. Bubbles read "Koe: …" / "You: …". The needle and vote bar expose values in words. Jumps expose a "Mark done" / "Not done yet" accessibility action. All text uses Dynamic Type; previews include accessibility sizes.

## Copy rules

Short, second person, no exclamation marks, no guilt. Koe asks, never scolds: "What's really in the way?" not "You failed again."

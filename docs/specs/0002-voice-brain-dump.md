# 0002 · Voice brain dump

Asked by Dylan, 2026-12-04: "I think voice should be a first class feature. I can't type what I want I need a brain dump."

## Problem
Typing what's on your mind is slow and makes you edit yourself. The reset's hard questions and Koe's capture both assume typing.

## What we're building
1. **Brain dump in Koe.** The coach input shows a mic whenever the field is empty. Tapping it opens a full-screen brain dump that starts listening at once, shows a Listening tile and a timer, streams the words (settled in ink, still-forming in gray), and offers prompts when you're stuck. One big Done button.
2. **Koe sorts it.** The dump appears in the thread as a "Brain dump · 1:42" block. Clauses that start like an action or carry a when become commitments (Added card with Undo); everything else is echoed back as "Also on your mind, not to-dos". With Apple Intelligence on, the capture agent refines the to-dos; the sorter is the always-available fallback (`Core/BrainDump.swift`).
3. **Talk instead everywhere you write.** Morning, interrupt and evening answers, and Your Path's "where do you want to be / where are you today", get a "Talk instead" button; words stream into the field.

## Privacy
Transcription is on device (SpeechAnalyzer + SpeechTranscriber, iOS 26). Audio is never written to disk or sent. Only the transcript is kept, in the same local document as everything else. Mic and speech permissions are asked the first time you tap the mic, with a plain explanation; if denied, a note links to Settings.

## Acceptance
- From `coach.empty`, mic → speak → Done yields an Added card for the to-dos and a notes message for the rest (UI test `testBrainDumpSortsIntoTodos`, scripted engine).
- `BrainDump.sort` keeps to-dos and thoughts apart, drops filler (`BrainDumpTests`).
- While waiting for a "what got in the way" reason, a dump is saved as the reason, not sorted.
- Only one dictation runs at a time; other mic buttons are disabled while one listens.
- VoiceOver: mic, Talk instead and Done have labels; the transcript is selectable text.

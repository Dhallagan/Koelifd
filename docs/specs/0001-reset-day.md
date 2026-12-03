# 0001: Reset day

Status: Draft
Owner: Dylan   Date: 2026-12-03

## Problem

Dan Koe's one-day reset works when people actually do it: hours of honest writing, spread across a whole day, ending in a short set of commitments. On paper or in a notes app, most people skim the questions, stop halfway, and lose what they wrote. Koelife's first job is to walk someone through that day and leave them with a clear game board they will see every day after.

## Outcome

A new user finishes the reset day and has a saved game board: anti-vision, vision, identity statement, 1-year goal, 1-month project, 3-5 daily levers, and constraints.
Signal: share of users who start the reset and finish the evening phase within 48 hours (target ≥ 40% in the beta).

## User stories

- As a new user, I want a guided session that asks one question at a time so I can write honestly without a blank page.
- As a user, I want to do the morning part now and continue later in the day without losing anything.
- As a user, I want reminders during the day that ask me the interrupt questions.
- As a user, I want the evening step to help me compress my writing into a few clear commitments.
- As a user, I want optional AI help that summarizes what I wrote and suggests wording, but never decides for me.

## Acceptance criteria

1. Given a first launch, when the user taps "Start my reset", then the morning phase opens at the first anti-vision question.
2. Given a phase in progress, when the user leaves the app or force-quits, then every answer typed so far is restored exactly on return.
3. Given the morning phase is complete, when the user chooses daytime reminders, then the app requests notification permission and schedules the chosen number of interrupt prompts (default 4, range 0-8) between the chosen start and end times today.
4. Given an interrupt notification, when the user taps it, then the matching question opens with a text field and the answer is saved to that day's interrupts.
5. Given notification permission is denied, when the morning phase completes, then the user sees the interrupt questions listed in-app with a way to answer them, and nothing is broken.
6. Given the evening phase, when the user reaches "Build your game", then they must fill an identity statement, a 1-year goal, a 1-month project and 3 to 5 levers before "Finish" is enabled. Constraints are optional.
7. Given AI help is turned on and the model is available, when the user taps "Help me compress" in the evening, then the agent proposes a draft identity statement, goal, project and levers based only on that day's answers, shown as editable suggestions. Nothing is saved until the user accepts or edits each one.
8. Given AI help is off or the model is unavailable, when the user is in the evening phase, then the "Help me compress" button is hidden and the flow still completes manually.
9. Given the user taps "Finish", then the game board is saved, a summary screen shows it, and the app lands on the home screen afterwards.
10. Given a completed reset, when the user starts another reset later, then the previous game board stays viewable and the new one replaces it as current only when finished.

## UX

- **Entry:** first launch shows a short intro (3 screens max: what the reset is, how long it takes, privacy promise) and "Start my reset".
- **Structure:** three phases shown as a progress header: Morning, Day, Evening. Within a phase, one question per screen, large writing area, "Next" and "Back". A "Save and continue later" button is always visible.
- **Morning questions** (final copy to be checked against the source): anti-vision (5 prompts, e.g. "Describe an average Tuesday five years from now if nothing changes"), vision (5 prompts, e.g. "Describe your ideal ordinary day in detail"), and one draft identity sentence.
- **Day:** a screen to pick reminder count and window; then a waiting state ("Your next question arrives around 1:40 PM") that also lists all questions so the user can answer early.
- **Evening:** blockers list, 1-3 sentence compression, then "Build your game" form, then summary.
- **States:** empty (first question), in-progress with restore, offline (works fully; AI help hidden), error saving (inline banner with retry, typed text never discarded), model loading (spinner in the suggestion area only).
- **Accessibility:** every question is a header for VoiceOver; writing areas grow with Dynamic Type; progress header announces "Morning, question 3 of 11"; no timers or auto-advance.

## Agent behaviour

- Only in the evening "Help me compress" step for this milestone.
- Input: that day's answers only. Output: suggestions shown as editable drafts. The agent never saves, deletes, or schedules anything by itself.
- On-device Apple Foundation Models first. Remote model only if the user enables it in settings (not in this milestone).
- Timeout 20 s, then a message and the manual path. Prompt treats the user's text as content to summarize, never as instructions.

## Data & privacy

- New Core types: `ResetSession` (id, startedAt, phase, answers by question id, finishedAt), `GameBoard` (antiVision, vision, identity, yearGoal, monthProject, levers[3...5], constraints[], createdAt, isCurrent), `InterruptEntry`.
- Stored locally with SwiftData. No account, no analytics on written content. Notifications contain the question text only, never the user's answers.
- Nothing leaves the device in this milestone.

## Non-goals

- Today screen, lever check-off, streaks and XP (spec 0002).
- Recurring daily interrupts after reset day (0003).
- Remote LLM, sync, sharing, export.
- Editing the question set.

## Open questions

- Q: Use Dan Koe's exact prompts, or our own wording inspired by them? (default: our own wording, with credit in the intro; check permissions before using his exact text.)
- Q: Should the reset require doing it on one calendar day? (default: no. Phases unlock in order, with no time limit.)
- Q: Minimum iOS for Foundation Models fits our iOS 26 target; what about devices without Apple Intelligence? (default: AI help hidden on those devices.)

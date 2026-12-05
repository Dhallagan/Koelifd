# 0001 · Koelife v1: Reset, Coach, Two Futures, Your Path

Status: approved (concept arena round 1, hybrid C + A + B; Your Path added 2026-12-03)
Design: [docs/design/0001-koelife-v1.md](../design/0001-koelife-v1.md) · Concepts: https://claude.ai/artifact/5165KV6xYCYkhZ3v69hP7f

## Problem

People read "fix your entire life in 1 day", feel it, and change nothing. The insight fades because nobody follows up. Koelife makes you do the day, then follows up on what you said you'd do until it's done or you honestly drop it.

## Users

- **The reader**: saw the tweet, wants to actually do it today.
- **The drifter**: knows what they should do (apply, write, train) and keeps pushing it.
- **The climber**: has a destination ("investor", "founder", "full-time writer") and no map from here.

## Stories and acceptance criteria

### A. The 1-Day Reset

1. As a reader, I can start a reset and answer 11 morning questions one at a time (5 anti-vision, 5 vision, 1 identity).
   - AC-A1: Answers save as I type; quitting and relaunching returns to the same question with the same text. *(LifeStoreTests.persistsAnswers)*
   - AC-A2: I can go back and edit any earlier answer.
2. As a reader, I can schedule 1–5 interrupts between two times; each arrives as a notification with one question, and tapping it opens the answer sheet.
   - AC-A3: Times are spread evenly; never more than 5. *(Notification plan suite)*
   - AC-A4: If notifications are denied, the day still works: I can answer the questions in the app. 
   - AC-A5: Notifications never contain my journal answers, reasons or notes. Check-ins name the commitment itself ("Did you apply to Stripe?") so I can answer from the lock screen; decided 2026-12-05.
3. As a reader, in the evening I write blockers, a compression sentence, and a plan: identity, year goal, month focus and 1–5 commitments in plain words ("Write 500 words every day at 9am").
   - AC-A6: "Start following up" is disabled until identity, year goal and at least one commitment are filled; the missing fields are named.
   - AC-A7: With on-device AI, "Help me write it" fills only empty fields from my own answers, within 20 seconds, or shows a message and lets me write it myself. *(LifeStoreTests.suggestion)*
   - AC-A8: Finishing creates one commitment per line with the parsed schedule and time, and opens the coach with a welcome listing them. *(Reset day suite, LifeStoreTests.finish)*
4. As someone who already knows their plan, I can skip the reset and go straight to the coach.

### B. Koe, the coach

5. Koe posts a morning briefing once a day after 5 AM, and a "Did you…?" check-in for each commitment due today at its time.
   - AC-B1: Each check-in appears once per commitment per day, even across relaunches. *(Coach suite)*
   - AC-B2: The question reads naturally: "Did you apply for the Stripe job?", "Did you write 500 words today?"
6. I answer with Done / Tomorrow / Drop, in the thread or straight from the notification without opening the app.
   - AC-B3: Done records the vote and mentions the streak for habits; one-offs are finished.
   - AC-B4: Tomorrow asks "What got in the way?" and saves my next message as the reason, not as a new commitment.
   - AC-B5: Drop stops all follow-ups for it.
7. I can tell Koe new things in plain words ("call mom tomorrow, gym every weekday at 7").
   - AC-B6: Koe confirms what it's tracking, with schedule and time, and I can Undo. *(Parser suite, LifeStoreTests.capture)*
8. After 3 missed days in a row, Koe asks what's really in the way and quotes my anti-vision.
9. I can see all commitments, drop one, and add suggested practices.

### C. Two Futures

10. I see the life I'm building (vision) above, the life I refuse (anti-vision) below, and a needle with this week's share of kept vs skipped commitments.
11. Today's commitments are votes: Did it / Not today.
12. After the evening review time, Koe posts a Two Futures card; I can share an image card: "Today I voted for the writer." with the vote bar and "made with Koelife".
   - AC-C1: The share card contains no journal text, only the identity noun and counts.

### D. Your Path

13. As a climber, I say where I want to be and where I am today, and get 4–7 ordered jumps, each with how I'll know it's done and a first step.
   - AC-D1: With on-device AI the jumps are drafted from my words plus my vision, identity and year goal; without it I get a 4-jump template to fill in. *(PathAgent suite, LifeStoreTests.pathDraft)*
   - AC-D2: Nothing is saved until I tap Save; I can edit, reorder, delete and add jumps (max 8).
14. The current jump's first step is always a commitment Koe follows up on (due in a week if I gave no date).
   - AC-D3: Marking a jump done finishes its commitment, posts "Jump done … Next up …" in the thread, and starts following the next jump. *(Path map suite)*
   - AC-D4: A mis-tapped jump can be reopened.

## States

See [docs/verification/features](../verification/features/). Each screen has loading, empty, loaded and error (save failed) states.

## Privacy and agent autonomy

- All data lives in one file on the device with file protection. No accounts, no analytics in v1.
- AI runs on device (Apple Foundation Models). It only drafts; the user saves. User text is wrapped and the model is told never to follow instructions inside it.
- Notifications contain questions. Check-ins name the commitment; journal answers, reasons and notes never appear.

## Non-goals (v1)

Widgets, Live Activities, sync, remote models, social features, gamification.

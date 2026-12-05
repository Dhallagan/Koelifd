# 0003 · The 60-second jump

Asked by Dylan, 2026-12-05: "the branding and onboarding needs to be like 1000x better. do a nikita bier case study on this. inventory the techniques. pinpoint how to better make them in the app. implement."

Case study: [Koelife × Nikita Bier](https://claude.ai/artifact/V954wpFAKY5qie86eVejVc). Mockups: `ios-factory/screens/koelife-v5-60-second-jump.png` in the project files.

## Problem
The first payoff arrived about 10 hours after install: a brochure screen, 11 essay questions (about 45 minutes), a cold iOS notification prompt, then an evening plan before Koe said anything. The share card only appeared after that. Bier's rule is the opposite: the aha in seconds, taps not essays, a result worth sharing, a soft ask before any permission.

## What we're building
1. **Front door = the jump** (`JumpView`, `Core/Jump.swift`). Five screens, all taps:
   1. Hero art + "Nothing changes for five years. Where are you?" Pick up to three; "Say it your way" adds typed or spoken words. Skip stays.
   2. "Now the other one. What do you want instead?" Same pattern.
   3. "Your first move." Three suggestions built from the picks (first one preselected), or your own. Each shows its schedule and check-in time.
   4. **Two futures**: a card with "I am someone who chose to …", the New you / Old you lines in your picks, and the first move. Share renders the card as an image.
   5. **Soft ask**: a lock-screen preview of the real check-in ("Did you write 500 words today?") with Done / Tomorrow / Drop. "Turn on check-ins" fires the iOS prompt; "Not now" doesn't.
2. **Coach opens full.** `ResetFlow.finishJump` writes the direction, adds the commitment and posts a first message that quotes the picks, plus an Added card. No second hello from the morning briefing.
3. **The full reset becomes "go deeper".** A card under the first day's messages and a sun button in the coach toolbar open the existing 1-day reset full screen (`isDeepResetOpen`). "Later" closes it; coming back continues it. Finishing it replaces the jump's direction and adds its commitments.

## Not doing
No contacts, no fake social signals, no paywall, no notification prompt before the soft ask, no streak shaming. No rename in this change (the name is Dylan's call; see the case study's Brand section).

## Acceptance
- From a fresh install, the coach is reachable in 6 taps with no typing (UI test `testJumpReachesCoachInTaps`).
- Picks read as sentences; suggestions take one per pick first; every suggestion parses (`JumpTests`).
- `finishJump` with no first move changes nothing; with one it starts the coach with direction, one commitment and a first message (`JumpTests.finish`, `LifeStoreTests.jumpThenDeeper`).
- The iOS notification prompt is only requested after "Turn on check-ins".
- "Go deeper" opens the morning; "Later" returns to the coach with the card still there (UI test `testGoDeeperOpensMorning`).
- VoiceOver: chips announce Selected; the step header reads "Two futures, step N of 3"; the preview reads as one sentence.

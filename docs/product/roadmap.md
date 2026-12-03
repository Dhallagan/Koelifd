# Koelife product roadmap

Source idea: Dan Koe, "How to fix your entire life in 1 day" (Jan 2026). Check wording against the original at letters.thedankoe.com before quoting it in product copy.

## The idea in one paragraph

People don't change through resolutions. They change when their identity and goals change. The protocol does that in one day: in the morning, dig up the life you refuse to live (anti-vision) and the life you want (vision). During the day, interrupt autopilot with pointed questions. In the evening, compress it into an identity statement and a "game": a 1-year goal, a 1-month project, a few daily levers, and constraints. Koelife makes that day easy to do, keeps the game alive every day after, and uses an agent as a coach that remembers what you said.

## Core objects (the "game board")

| Object | Meaning | Cadence |
| --- | --- | --- |
| Anti-vision | The life you refuse to live (lose condition) | Written once, revisited monthly |
| Vision | The life and person you are becoming (win condition) | Written once, revised monthly |
| Identity statement | One "I am ..." sentence | Revised as you grow |
| 1-year goal | Main quest | Yearly |
| 1-month project | Current chapter | Monthly |
| Daily levers | 3-5 keystone actions | Daily check-off |
| Constraints | What you will not do or allow | Ongoing |
| Interrupts | Questions answered during the day | A few per day |
| Reflections | Evening synthesis entries | Daily |

## Milestones

| # | Spec | What ships | Why first |
| --- | --- | --- | --- |
| M1 | 0001 Reset day | Guided morning / daytime / evening flow that produces the game board | It's the core ritual; everything else reads from its output |
| M2 | 0002 Today | Home screen: identity line, today's levers to check off, current project, streak and XP | Makes the game daily |
| M3 | 0003 Autopilot interrupts | Scheduled local notifications with a question; one-tap journal reply | The daytime phase, and the main retention loop |
| M4 | 0004 Evening review + coach | Evening reflection, and an agent that reads the day's entries and suggests the next smallest step | The "agentic" part, built on real user data |
| M5 | 0005 Monthly reset | Close the month's project, review anti-vision/vision, pick the next project | Keeps the game from going stale |

Later: widgets and Live Activity for levers, Apple Health signals as lever evidence, iCloud sync, export.

## Product principles

1. **One ritual, done well.** The reset day is the product. Don't add features that don't feed the game board.
2. **The user's words, not ours.** The agent asks, reflects back, and compresses. It never writes the user's vision for them.
3. **Private by default.** Everything is stored on-device. LLM help is opt-in, on-device first (Foundation Models), and sends only the entry being worked on.
4. **Game, not guilt.** Streaks and XP reward showing up. Missed days get a reset prompt, not a shame screen.
5. **Small daily surface.** Opening the app should take 10 seconds on a normal day.

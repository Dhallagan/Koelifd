# Reset day

Spec: docs/specs/0001-reset-day.md · Design: docs/design/0001-reset-day.md · Status: planned

## States

| ID | Screen | How to reach | Must be true (checks) |
| --- | --- | --- | --- |
| `reset.intro.p1` | Intro page 1 | fresh install, `launch` | "Start my reset" reachable; page "1 of 3" announced |
| `reset.intro.p3` | Intro page 3 | `launch reset.intro.p3` | Start button is the prominent action |
| `reset.morning.q1` | Morning Q1 | tap `reset.start` from intro | Progress "Morning · 1 of 11"; editor empty with placeholder (AC1) |
| `reset.morning.q3` | Morning Q3, partially typed | `launch reset.morning.q3` | Fixture text visible; "Saved" shown |
| `reset.morning.q3.restored` | Q3 after relaunch | from `reset.morning.q3`: type, terminate, `launch` | Text identical to before termination (AC2) |
| `reset.morning.q3.saveFailed` | Save error banner | `launch reset.morning.q3.saveFailed` | Banner with Retry; typed text still present |
| `reset.morning.q11` | Identity draft | `launch reset.morning.q11` | "I am…" prompt |
| `reset.day.setup` | Reminder setup | `launch reset.day.setup` | Stepper default 4, range 0–8; window 9 AM–6 PM (AC3) |
| `reset.day.setup.denied` | Permission denied | `launch reset.day.setup.denied` | Inline note; can continue (AC5) |
| `reset.day.waiting` | Waiting | `launch reset.day.waiting` | Next question time shown; all questions listed |
| `reset.day.answer` | Interrupt sheet | tap a question, or open notification deep link | Saves into today's interrupts (AC4) |
| `reset.evening.blockers` | Blockers | `launch reset.evening.blockers` | Can add rows |
| `reset.evening.compress` | Compress | `launch reset.evening.compress` | "Help me compress" visible only when AI available (AC7, AC8) |
| `reset.evening.compress.noAI` | Compress, AI unavailable | `launch reset.evening.compress.noAI` | Button absent; flow continues |
| `reset.evening.game.invalid` | Build your game, incomplete | `launch reset.evening.game.invalid` | Finish disabled; footer says what's missing (AC6) |
| `reset.evening.game.valid` | Build your game, complete | `launch reset.evening.game.valid` | Finish enabled |
| `reset.summary` | Summary | tap Finish from `reset.evening.game.valid` | Board saved; "Go to my game" lands on Home (AC9) |

## Transitions

```
intro.p1 → intro.p3 → morning.q1 → … → morning.q11 → day.setup ─(allow)→ day.waiting ⇄ day.answer
                                                         └(deny)→ day.setup.denied → day.waiting
day.waiting → evening.blockers → evening.compress → evening.game.invalid → evening.game.valid → summary → home
any state ─(Save & exit)→ home with "Continue your reset" → same state
```

## Gotchas

- Notifications can't be delivered on demand in the simulator; use `xcrun simctl push` with a payload or the in-app question list to reach `reset.day.answer`.
- AI availability is faked by the scripted model under `-ui-testing`; `.noAI` states set it unavailable.

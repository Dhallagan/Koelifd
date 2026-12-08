# 1-Day Reset

Code: `Packages/KoelifeKit/Sources/FeatureReset`, `Packages/KoelifeCore/Sources/Core/Reset.swift`, `Jump.swift`. Spec: 0001 §A, 0003 (the 60-second jump).

| State | Seed | How to reach by hand | Must be true |
| --- | --- | --- | --- |
| `reset.intro` | `reset.intro` | Fresh install | The welcome: engraved hero, "Koelife" (`welcome.title`), one line on two futures; `welcome.start` (Start your journey), `welcome.import` (Start with what ChatGPT or Claude knows) and `reset.skip`. Shown only with no import and no reset saved |
| `jump.first` | `jump.first` | `reset.intro`, tap `welcome.start` | The jump, step 1, no hero: "Nothing changes for five years. Where are you?", six `jump.pick.ap.*` chips + `jump.pick.own`; `jump.import` hittable without scrolling; `jump.next` disabled until a pick; `reset.skip` visible |
| `jump.import` | `reset.intro`, tap `welcome.import` | `jump.first`, tap `jump.import` | Closing the sheet after opening it from the welcome lands on step 1. Sheet "What your AI knows": the prompt (`about.prompt`), `about.copy` (label turns to Copied), `about.share`, Open ChatGPT / Open Claude links, `about.paste`, `about.answer`; `about.save` disabled while empty; a paste under 80 characters shows `about.notice` and saves nothing; `about.privacy` says it stays on this iPhone |
| `jump.imported` | `jump.imported` | Import saved, not onboarded | Opens on step 1 (no welcome). Step 1's `jump.import` row reads "Koe read what your AI knows"; on `jump.move`, the import's first two moves come before the picks' suggestions |
| `jump.import.review` | `jump.imported`, tap `jump.import` | Paste an answer, `about.save` | The summary opens with a "Koe will set up" card: who you're becoming (hidden when it repeats the vision), the life you want, the life you refuse, this year, this month, "Koe checks on" with the moves (undated ones due today), and `about.setUp` ("Set up Koe with this"). Tapping it finishes onboarding: direction written, moves added as commitments, Koe's first message quotes the identity and lists them, then the coach (Two Futures shows the imported vision and anti-vision). After onboarding the button reads "Update Koe with this", fills only the parts the import has, skips moves already in the list, and Koe says what changed |
| `jump.wants` | `jump.first`, pick + `jump.next` | — | "What do you want instead?", six `jump.pick.w.*` chips; Back keeps the step-1 picks |
| `jump.move` | `jump.wants`, pick + `jump.next` | — | Three suggested moves from the picks, first one checked, each with schedule + bell tags; "Something else…" opens a field with Talk instead |
| `jump.futures` | `jump.move`, `jump.next` | — | "Two futures" card: identity line, chart (dotted climb, dashed Autopilot), New you / Old you in the picks, First move; `jump.hold` and `jump.share` |
| `jump.checkins` | `jump.futures`, `jump.hold` | — | Dark top with the check-in time and a notification preview "Did you …?" with Done / Tomorrow / Drop; `jump.notifications.on` and `jump.notifications.later` |
| `reset.morning` | `reset.morning` | From the coach, `coach.deeper.card` or `coach.deeper` | Question 1 of 11 with "The life you refuse"; first answer prefilled in the seed; `morning.back` disabled. The seed isn't onboarded, so `reset.quickStart` shows top right (from the coach it's `reset.later` instead) |
| `reset.before-onboarding` | `reset.before-onboarding` | A reset started in a build before the jump, left mid-morning | Morning question 4 with `reset.quickStart` top right. Tapping it sets the reset aside (answers kept, `setAsideAt` saved, survives relaunch, its interrupts stop) and opens the jump on step 1. After the jump the coach's card reads "Continue the full 1-day reset" and opens it where it stopped |
| `reset.morning.vision` | — | Next ×5 from morning | Blue heading "The life you want" |
| `reset.day` | `reset.day` | "Finish the morning" | Scheduling card visible; 5 interrupt rows, the first answered |
| `reset.day.interrupt` | `reset.day` then tap a row | Tap an interrupt notification | Sheet with bell + time, the question and a notes field; `interrupt.save` stores the answer and dismisses |
| `reset.evening` | `reset.evening` | `day.evening` | Blockers step with the seeded text; Next leads to compression, then the plan |
| `reset.plan` | `reset.evening`, Next ×2 | — | Paper Form prefilled; `plan.finish` enabled; "Help me write it" only when AI is on |

Transitions: `jump.notifications.on` / `.later` → `coach.after-jump` (only `.on` asks iOS for notifications). `plan.finish` → `coach.active`-like thread with the welcome message and a Tracking card, and the full-screen reset closes. `reset.later` closes the full reset and keeps its answers. `reset.skip` → `coach.empty`.

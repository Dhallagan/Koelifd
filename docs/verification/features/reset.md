# 1-Day Reset

Code: `Packages/KoelifeKit/Sources/FeatureReset`, `Packages/KoelifeCore/Sources/Core/Reset.swift`, `Jump.swift`. Spec: 0001 §A, 0003 (the 60-second jump).

| State | Seed | How to reach by hand | Must be true |
| --- | --- | --- | --- |
| `reset.intro` | `reset.intro` | Fresh install | The jump, step 1: engraved hero, "Nothing changes for five years. Where are you?", six `jump.pick.ap.*` chips + `jump.pick.own`; `jump.next` disabled until a pick; `reset.skip` visible |
| `jump.import` | `reset.intro`, tap `jump.import` | — | Sheet "What your AI knows": the prompt (`about.prompt`), `about.copy` (label turns to Copied), `about.share`, Open ChatGPT / Open Claude links, `about.paste`, `about.answer`; `about.save` disabled while empty; a paste under 80 characters shows `about.notice` and saves nothing; `about.privacy` says it stays on this iPhone |
| `jump.imported` | `jump.imported` | Import saved, not onboarded | Step 1's `jump.import` row reads "Koe read what your AI knows"; on `jump.move`, the import's first two moves come before the picks' suggestions |
| `jump.wants` | `reset.intro`, pick + `jump.next` | — | "What do you want instead?", six `jump.pick.w.*` chips; Back keeps the step-1 picks |
| `jump.move` | `jump.wants`, pick + `jump.next` | — | Three suggested moves from the picks, first one checked, each with schedule + bell tags; "Something else…" opens a field with Talk instead |
| `jump.futures` | `jump.move`, `jump.next` | — | "Two futures" card: identity line, chart (dotted climb, dashed Autopilot), New you / Old you in the picks, First move; `jump.hold` and `jump.share` |
| `jump.checkins` | `jump.futures`, `jump.hold` | — | Dark top with the check-in time and a notification preview "Did you …?" with Done / Tomorrow / Drop; `jump.notifications.on` and `jump.notifications.later` |
| `reset.morning` | `reset.morning` | From the coach, `coach.deeper.card` or `coach.deeper` | Question 1 of 11 with "The life you refuse"; first answer prefilled in the seed; `morning.back` disabled |
| `reset.morning.vision` | — | Next ×5 from morning | Blue heading "The life you want" |
| `reset.day` | `reset.day` | "Finish the morning" | Scheduling card visible; 5 interrupt rows, the first answered |
| `reset.day.interrupt` | `reset.day` then tap a row | Tap an interrupt notification | Sheet with bell + time, the question and a notes field; `interrupt.save` stores the answer and dismisses |
| `reset.evening` | `reset.evening` | `day.evening` | Blockers step with the seeded text; Next leads to compression, then the plan |
| `reset.plan` | `reset.evening`, Next ×2 | — | Paper Form prefilled; `plan.finish` enabled; "Help me write it" only when AI is on |

Transitions: `jump.notifications.on` / `.later` → `coach.after-jump` (only `.on` asks iOS for notifications). `plan.finish` → `coach.active`-like thread with the welcome message and a Tracking card, and the full-screen reset closes. `reset.later` closes the full reset and keeps its answers. `reset.skip` → `coach.empty`.

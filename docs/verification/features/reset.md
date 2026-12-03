# 1-Day Reset

Code: `Packages/KoelifeKit/Sources/FeatureReset`, `Packages/KoelifeCore/Sources/Core/Reset.swift`. Spec: 0001 §A.

| State | Seed | How to reach by hand | Must be true |
| --- | --- | --- | --- |
| `reset.intro` | `reset.intro` | Fresh install | "One honest day." and three steps; `reset.start` and `reset.skip` visible |
| `reset.morning` | `reset.morning` | Tap `reset.start` | Question 1 of 11 with "The life you refuse"; first answer prefilled in the seed; `morning.back` disabled |
| `reset.morning.vision` | — | Next ×5 from morning | Section label "The life you want"; same plain background |
| `reset.day` | `reset.day` | "Finish the morning" | Scheduling card visible; 5 interrupt rows, the first answered |
| `reset.day.interrupt` | `reset.day` then tap a row | Tap an interrupt notification | Plain sheet with the time in mono and the question; `interrupt.save` stores the answer and dismisses |
| `reset.evening` | `reset.evening` | `day.evening` | Blockers step with the seeded text; Next leads to compression, then the plan |
| `reset.plan` | `reset.evening`, Next ×2 | — | Paper Form prefilled; `plan.finish` enabled; "Help me write it" only when AI is on |

Transitions: `plan.finish` → `coach.active`-like thread with the welcome message and a Tracking card. `reset.skip` → `coach.empty`.

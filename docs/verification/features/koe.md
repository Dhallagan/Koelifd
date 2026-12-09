# Koe, the persistent agent

Code: `Packages/KoelifeCore/Sources/Core/Koe/`, `Packages/KoelifeCore/Sources/AgentKit/KoeWriter.swift`, `Packages/KoelifeKit/Sources/LifeKit/LifeStore+Koe.swift`, `Packages/KoelifeKit/Sources/FeatureCoach/Koe*.swift`, `App/Heartbeat.swift`, `server/`. ADR 0004.

| State | Seed | Must be true |
| --- | --- | --- |
| `koe.agent` | `koe.agent` | Thread shows an "Interrupt" bubble and a proposal card with `proposal.option.0` "Make it smaller", `.1` "Drop it", `.2` "Keep it" |
| `koe.shrink.asked` | `koe.agent`, tap `proposal.option.0` | Card collapses to "✓ Make it smaller"; Koe asks for the smallest version; typing one renames the commitment and Koe confirms |
| `koe.settings` | `koe.agent`, tap `coach.agent` | Sheet "Koe": `koe.running` on, Delivery "On this iPhone", the game (stakes, win, mission), boss fight with days left and quest toggles, the rule "No work after 10 PM", reach steppers, the watch checklist, memory with a correction and a learned entry, "What Koe did" |
| `koe.paused` | `koe.settings`, turn off `koe.running` | Footer says Koe sends nothing on its own; no interrupts or nudges are planned (check-ins still are) |

Seeded states other than `koe.agent` start with Koe paused so their threads stay stable.

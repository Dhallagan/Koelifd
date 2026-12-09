# ADR 0004: Koe as a persistent agent

Date: 2026-12-08 · Status: accepted

## Context

Dylan asked for Koe to become a persistent, always-on agent for his goals, following LangChain's "Building persistent agents" (goal-oriented, always-on, improves over time; designed, observed and governed). The north star ("Koe steers") named the gaps: Koe only spoke when the app was open, interrupts stopped after reset day, drift meant only "3 misses", and the game had no shape (no boss fight, no rules, no weekly or monthly loop).

## Decision

Map each part of the post onto Koelife. The phone stays the source of truth; a small Vercel server is the always-on edge.

| Post | Koelife |
| --- | --- |
| Harness: context management, progressive disclosure | `KoeContext`: persona + method always, only the matching skill (interrupt, silence, weeklyReview, rule, followUp), only memories that share words with the draft, only fields the destination may see |
| Middleware, guardrails | `KoeContext.accept` rejects long, multi-paragraph or quote-dropping rewrites; fixed wording always works without a model |
| Self-scheduling tool | `KoeRuntime.scheduleSelf`; used after a "Tomorrow" reason to follow up next morning |
| Memory as files, three scopes | `MemoryEntry` (user and agent scope, keyed text) + `KoeMethod.principles` (org scope, read-only) |
| Memory sources: seed, feedback, outcomes, discovery | Seeded from the reset and AI import; corrections in Koe's settings (pinned); outcomes from traces; discoveries from reasons and interrupt answers |
| Dreaming | `KoeDreaming` nightly: prunes stale memory, learns answer hours (interrupts lean toward them), backs off after 5 ignored interrupts, finds the word that keeps showing up in slip reasons |
| Runs, queue and priority, double texting | `KoeRuntime.enqueue/drain`: a saved inbox; interactive runs first; ticks and heartbeats collapse (enqueue strategy) |
| Durable execution | The inbox and every schedule key live in `LifeState`; a background run saves the event before running, so a cut-off run finishes on next launch; delivered keys make replays idempotent |
| Developer schedules | `KoeClock`: daily interrupts (1–3, random but repeatable), Sunday boss review, boss-fight end, rule checks, silence check |
| Heartbeat (OpenClaw) | `HeartbeatItem` checklist run on every trigger; dreaming can change it; the person can switch items off |
| Triggers | Real-world: opening, notification taps, answers. Developer: the clock. Agent: self-scheduled. Background: `BGAppRefreshTask` and the server's silent wake push |
| Channels | Thread, local notifications, and APNs push from the server |
| Traces, delayed outcomes | `RunTrace` per run with steps and sends; outcome (answered or ignored) attached up to 6 hours later; shown in "What Koe did" |
| Governance: kill switch, budgets, permissions | `KoePolicy`: pause, quiet hours, daily budget that backs off when ignored or on track, `askFirst` actions become `Approval` cards (shrink, drop, boss fight result, redo reset) |
| Credentials and egress | Anthropic key only on the server (or Dylan's internal direct key); `KoeEgress.toClaude` sends identity, stakes, win, mission, boss title and the draft; memory, reasons and journal answers never leave the phone |
| Agent server and runtime | `server/` on Vercel: `sync`, `write`, and a 15-minute `heartbeat` schedule that pushes due messages once and wakes the phone |

## Consequences

- Koe texts first with the app closed through local notifications (no setup) and, once the server and push are set up, through push with Claude's wording.
- The game has a shape: stakes, win, mission, a boss fight with an end date and quests, rules.
- New data leaves the phone only with the server configured: the next 3 days of Koe's worded messages and the push token. Privacy labels must mention this before a public release.
- Push needs the Push Notifications capability and a regenerated profile; until then `KOELIFE_ENTITLEMENTS` stays empty and the app builds as before.
- Not built: multiplayer (Koelife is single-person), LangSmith-style trace search and evals beyond unit tests, sandboxes (Koe runs no code).

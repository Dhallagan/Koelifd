---
name: retro
description: Run a short retrospective after a Koelife feature, release or incident and turn its lessons into durable improvements to the factory itself — CLAUDE.md rules, skills, agent prompts, the state map and ADRs. Use after each merged feature, after a bad bug or failed release, or when the same review comment keeps recurring.
---

# Retro: make the factory learn

The factory only improves if lessons land in the files agents read.

## Steps

1. **Gather facts.** The PR(s), review comments, CI failures, bugs found by `/verify-app`, `/sim-testers` or users, and time spent per station.
2. **Answer four questions** in `docs/retros/YYYY-MM-DD-<slug>.md` (create the folder if needed):
   - What went well that we should keep doing?
   - What went wrong, and at which station should it have been caught?
   - Which review comments or fixes repeated?
   - What did an agent misunderstand, and what text would have prevented it?
3. **Change the factory.** For each lesson, pick the smallest durable fix and make it in the same PR:
   - A rule everyone must follow → `CLAUDE.md` (keep it short; move detail into a skill).
   - How to do a station better → that station's `SKILL.md`.
   - An agent behaving wrongly → its `.claude/agents/*.md`.
   - A missing check → the state map, a test, or a lint rule (prefer automation over prose).
   - A design or architecture decision → an ADR in `docs/adr/` (and update `docs/adr/README.md`'s index).
4. **Prune.** Delete rules nobody needs anymore; long instructions get ignored.

Keep a retro to one page and the factory changes to one PR titled `chore(factory): lessons from <slug>`.

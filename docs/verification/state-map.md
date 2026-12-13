# State map

State IDs are `feature.state` and match `App/Debug/StateSeeder.swift`. Launch any state with `scripts/sim launch <id>` (passes `-ui-testing -seed-state <id>`; fixed clock: Wed 2026-12-02, 6:30 PM). Status: **planned**, **live** (built and seedable), **verified YYYY-MM-DD** (last passed a live drive by `/maintain-state-map`).

| Feature | File | States | Status |
| --- | --- | --- | --- |
| 1-Day Reset | [features/reset.md](features/reset.md) | 13 | live, not yet verified on a simulator |
| Koe, the coach | [features/coach.md](features/coach.md) | 14 | live, not yet verified |
| Path and Two Futures | [features/futures.md](features/futures.md) | 10 | live, not yet verified |
| Your Path | [features/path.md](features/path.md) | 5 | live, not yet verified |
| Koe, the persistent agent | [features/koe.md](features/koe.md) | 4 | live, not yet verified |

## Global invariants (checked in every state)

- No text truncated at `accessibility-extra-extra-extra-large`.
- Every interactive element has an accessibility label and identifier.
- No user-written text appears in logs, notifications or the share card.
- Leaving and relaunching the app returns to the same state with the same text.
- A save failure shows the "Retry" banner and keeps everything typed.

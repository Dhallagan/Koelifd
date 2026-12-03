# State map

State IDs are `feature.area.state`. Status: **planned** (designed, not built), **live** (built and seedable), **verified YYYY-MM-DD** (last passed a live drive by `/maintain-state-map`).

| Feature | File | States | Status |
| --- | --- | --- | --- |
| Reset day | [features/reset-day.md](features/reset-day.md) | 17 | planned |

## Global invariants (checked in every state)

- No text truncated at `accessibility-extra-extra-extra-large`.
- Every interactive element has an accessibility label and identifier.
- Dark mode renders without unreadable text.
- No user-written text appears in logs or notifications.
- Leaving and relaunching the app returns to the same state with the same text.

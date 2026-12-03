# Your Path

Code: `Packages/KoelifeKit/Sources/FeatureFutures/PathView.swift`, `Packages/KoelifeCore/Sources/Core/Path.swift`, `AgentKit/Agents.swift` (`PathAgent`). Spec: 0001 §D.

| State | Seed | Must be true |
| --- | --- | --- |
| `path.empty` | `path.empty`, Two Futures tab | "Map my path" card (`path.map`) with the investor example |
| `path.editor` | `path.empty`, tap `path.map` | Destination prefilled with the year goal; `path.draft` enabled; Save disabled |
| `path.drafted` | `path.editor`, tap `path.draft` | 5 investor jumps (scripted model) or a 4-jump template (`coach.no-ai`), each editable; Save enabled |
| `path.active` | `path.active`, Two Futures tab | Timeline: Today → jump 1 done (gold, struck through) → jump 2 current on a white card with "Next: Move $500…" and `path.complete` → later jumps dimmed → flag |
| `path.jump-done` | `path.active`, tap `path.complete` | Jump 2 done, jump 3 current; Koe thread gains "Jump done: … Next up: Join a syndicate."; a commitment "Apply to 2 angel syndicates" exists |

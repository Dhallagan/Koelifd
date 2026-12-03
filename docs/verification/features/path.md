# Your Path

Code: `Packages/KoelifeKit/Sources/FeatureFutures/PathView.swift`, `Packages/KoelifeCore/Sources/Core/Path.swift`, `AgentKit/Agents.swift` (`PathAgent`). Spec: 0001 §D.

| State | Seed | Must be true |
| --- | --- | --- |
| `path.empty` | `path.empty`, Two Futures tab | "Where do you want to be?" empty view with `path.map` |
| `path.editor` | `path.empty`, tap `path.map` | Destination prefilled with the year goal; `path.draft` enabled; Save disabled |
| `path.drafted` | `path.editor`, tap `path.draft` | 5 investor jumps (scripted model) or a 4-jump template (`coach.no-ai`), each editable; Save enabled |
| `path.active` | `path.active`, Two Futures tab | Route card "Jump 2 of 5"; leg 01 "Made"; leg 02 current with "Next step: Move $500…" and `path.complete`; later legs tertiary; checkered flag destination |
| `path.jump-done` | `path.active`, tap `path.complete` | Jump 2 done, jump 3 current; Koe thread gains "Jump done: … Next up: Join a syndicate."; a commitment "Apply to 2 angel syndicates" exists |

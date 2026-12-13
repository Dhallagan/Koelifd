# Your Path

Code: `Packages/KoelifeKit/Sources/FeatureFutures/PathView.swift`, `Packages/KoelifeCore/Sources/Core/Path.swift`, `AgentKit/Agents.swift` (`PathAgent`), `AgentKit/ClaudeProxy.swift`, `proxy/` (Claude, ADR 0003). Spec: 0001 §D.

| State | Seed | Must be true |
| --- | --- | --- |
| `path.empty` | `path.empty`, Two Futures tab | A sketch of the two lines (dotted rising to the year goal or vision, dashed autopilot sinking) with an ink "Map my path" button (`path.map`) on it; no Your Path section until a path exists |
| `path.editor` | `path.empty`, tap `path.map` | Destination prefilled with the year goal; `path.draft` enabled; Save disabled |
| `path.drafted` | `path.editor`, tap `path.draft` | 5 investor jumps (scripted model) or a 4-jump template (`coach.no-ai`), each editable; Save enabled |
| `path.active` | `path.active`, Two Futures tab, tap `path.open` | Pie + destination title, "Jumps 1 of 5", jump 1 checked, jump 2 as an open card with its first step and `path.complete`, later jumps dimmed |
| `path.jump-done` | `path.active`, tap `path.complete` | Jump 2 done, jump 3 current; Koe thread gains "Jump done: … Next up: Join a syndicate."; a commitment "Apply to 2 angel syndicates" exists |
| `path.claude` | `path.claude`, Two Futures tab, tap `path.map` | No "On-device AI isn't available" line even though Apple Intelligence is off; footer `path.claude-note` says exactly what Map it sends to Claude; tap `path.draft` gives the 5 scripted jumps (stands in for Claude through the proxy, ADR 0003) |

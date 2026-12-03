# Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/FuturesView.swift`, `ShareCard.swift`, `Core/Coach.swift` (`TwoFutures`). Spec: 0001 §C.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Two Futures tab | Vision row (signal bar), needle "NN%" + week strip (`futures.needle`), anti-vision row (gray bar), Your Path, Today with Kept / Not today |
| `futures.voted` | `futures.active`, tap "Did it" | Row shows the "Voted toward" pill; needle and count update |
| `futures.share` | `futures.active`, tap `futures.share` | Green day-pass card "Today I voted for the writer." with week strip, "N of M kept", ticket divider, "made with Koelife", `share.link` |
| `futures.empty-direction` | `coach.empty`, Two Futures tab | Fallback lines ask to write the vision / anti-vision in a reset; "Nothing due today." |

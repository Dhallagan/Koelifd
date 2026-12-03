# Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/FuturesView.swift`, `ShareCard.swift`, `Core/Coach.swift` (`TwoFutures`). Spec: 0001 §C.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Two Futures tab | Vision panel (paper), needle "NN% toward" (`futures.needle`), anti-vision panel (ink), Your Path, Today with Did it / Not today |
| `futures.voted` | `futures.active`, tap "Did it" | Card shows "Voted for the life you want"; needle and count update |
| `futures.share` | `futures.active`, tap `futures.share` | Share card "Today I voted for …" with vote bar, "made with Koelife", `share.link` |
| `futures.empty-direction` | `coach.empty`, Two Futures tab | Fallback lines ask to write the vision / anti-vision in a reset; "Nothing due today." |

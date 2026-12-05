# Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/FuturesView.swift`, `ShareCard.swift`, `Core/Coach.swift` (`TwoFutures`). Spec: 0001 §C.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Two Futures tab | "★ Two Futures"; vision under its heading; "NN% toward" pie + day pies (`futures.needle`); refused life with ☾; Your Path project row (`path.open`); Today to-dos with checkboxes; Magic Plus (`futures.add`) |
| `futures.voted` | `futures.active`, tap "Did it" | Tap a Today checkbox: it fills blue and the count goes up; needle and count update |
| `futures.share` | `futures.active`, tap `futures.share` | White card "Today I voted for the writer." with one checkbox per commitment, pie + "N of M kept", "made with Koelife", `share.link` |
| `futures.empty-direction` | `coach.empty`, Two Futures tab | Fallback lines ask to write the vision / anti-vision in a reset; "Nothing due today." |

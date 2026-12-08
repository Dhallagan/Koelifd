# Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/FuturesView.swift`, `TwoPathsView.swift`, `ShareCard.swift`, `Core/Coach.swift` (`TwoFutures`), `Core/Trajectory.swift`. Spec: 0001 §C.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Two Futures tab | "★ Two Futures"; vision under its heading; "NN% toward" pie + day pies (`futures.needle`); refused life with ☾; Your Path project row (`path.open`); Today to-dos with checkboxes; Magic Plus (`futures.add`) |
| `futures.voted` | `futures.active`, tap "Did it" | Tap a Today checkbox: it fills blue and the count goes up; needle and count update |
| `futures.share` | `futures.active`, tap `futures.share` | White card "Today I voted for the writer." with one checkbox per commitment, pie + "N of M kept", "made with Koelife", `share.link` |
| `futures.empty-direction` | `coach.empty`, Two Futures tab | Fallback lines ask to write the vision / anti-vision in a reset; an empty week pie with "No check-ins yet" (never "50% toward" with nothing answered); "Nothing due today." |
| `futures.chart` | `futures.active`, Two Futures tab | "Old you, new you" heading; 3 months / 1 year / 5 years switch (`futures.horizon`, 1 year selected); chart (`futures.chart`) with a solid record line up to "Today", a dotted ink line rising through the remaining jumps as checkboxes (made ones filled), a gray dashed line ending at "Autopilot", and a light fill between them; "At your pace: kept N of M in the last two weeks"; "New you" with "<jump> by <month>" dates; "Old you" quoting the anti-vision; the "estimate, not a promise" line |
| `futures.chart-horizon` | `futures.active`, tap "5 years" in `futures.horizon` | The chart reaches the destination (bold, the last jump) and the dotted line flattens there; month labels show two-digit years |
| `futures.chart-empty` | `path.empty`, Two Futures tab | No "Old you, new you" heading, chart or explainer at all; the screen opens on "The life you're building". Your Path has the one "Map my path" button. Vision, identity and anti-vision show as one short line each (`AboutYouImport.brief`) |

# Path and Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/PathScreen.swift`, `TwoFuturesView.swift`, `TwoPathsView.swift`, `Core/Drift.swift` (`Drift`, `GameRules.daysHit`), `Core/Coach.swift` (`TwoFutures`), `Core/Trajectory.swift`. Spec: 0001 §C. Design: `docs/design/0006-path-and-koe.md`.

Three tabs: Path, Koe (opens first), Two Futures. Private by design: no share button or share card.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Path tab | Title "Your path"; drift headline (`path.drift`) like "+3 off autopilot" with "On track N of 7 days"; the drift chart; the week strip with today selected; Today to-dos with checkboxes; Goals bars when there's a boss fight (`path.goal.boss`, days left in red) or a year goal (`path.goal.year`); Your Path project row (`path.open`); Magic Plus (`futures.add`) |
| `futures.drift` | `futures.active`, Path tab | Chart: a gray dashed flat autopilot line labelled with the refused life; your solid line leaving it at "You left <date>" (an open ring at zero); red dots on slip days; a dotted line from today at your two-week pace, labelled with the destination; a light fill between your line and autopilot; "Today" rule |
| `futures.voted` | `futures.active`, tap a Today checkbox | It fills and the count goes up; the drift score and the day's dot update |
| `futures.week` | `futures.active`, tap an earlier day in the strip | That day's list: kept (checked), Moved / Dropped tags, open ones tagged "Missed" in red; tap a later day: what's due with its bell time; chevrons (`path.week.previous` / `path.week.next`) page weeks |
| `futures.empty-direction` | `coach.empty`, Path tab then Two Futures tab | Path: "Your line starts with your first commitment." instead of the chart, "Nothing due today." Two Futures: fallback lines ask to write the vision / anti-vision in a reset; no "Your words" |
| `futures.two` | `futures.active`, Two Futures tab | "★ Two Futures", "What you're working toward"; the old-you/new-you map; "New you" (vision, ★ identity) and "Old you" (☾ refused life) as one short line each; "Your words" (`futures.words`) folds open to the reset answers with their questions |
| `futures.chart` | `futures.active`, Two Futures tab | "Old you, new you" heading; 3 months / 1 year / 5 years switch (`futures.horizon`); chart (`futures.chart`) with the record line, the dotted line through the remaining jumps, the gray dashed autopilot line and the fill between |
| `futures.chart-horizon` | `futures.active`, tap "5 years" in `futures.horizon` | The chart reaches the destination and the dotted line flattens there |
| `futures.chart-empty` | `path.empty`, Two Futures tab | No "Old you, new you" chart; the Your Path row with the one "Map my path" button shows here and on Path |

# Path and Two Futures

Code: `Packages/KoelifeKit/Sources/FeatureFutures/PathScreen.swift`, `TwoFuturesView.swift`, `TwoPathsView.swift`, `Core/Drift.swift` (`Drift`, `GameRules.daysHit`), `Core/Coach.swift` (`TwoFutures`), `Core/Trajectory.swift`. Spec: 0001 §C. Design: `docs/design/0006-path-and-koe.md`.

Three tabs: Path, Koe (opens first), Two Futures. Private by design: no share button or share card.

| State | Seed | Must be true |
| --- | --- | --- |
| `futures.active` | `futures.active`, Path tab | Title "Your path" with a 🔥 streak chip (`path.streak`, best current streak, always shown) and "On the new line N of M days"; the drift chart (`path.drift`, no card): dashed flat Autopilot line, shaded record line from "Left <date>" (gray), the latest slip labelled "<Day> slip" in red, TODAY rule with "N pts off autopilot" (or "N pts behind autopilot") below the ink dot, dotted new line rising to the destination square (never sloping down, even when behind); to-do titles at most 2 lines; the week strip (uppercase month, day pills) with today selected; the day's to-dos as rows (`path.todo`) with notes like "9:00 AM · 3 in a row"; goal bars (`path.goal.boss`, days left in red; `path.goal.year`, %). No Magic Plus and no Your Path row here |
| `futures.drift` | `futures.active`, Path tab | Chart: a gray dashed flat autopilot line labelled with the refused life; your solid line leaving it at "You left <date>" (an open ring at zero); red dots on slip days; a dotted line from today at your two-week pace, labelled with the destination; a light fill between your line and autopilot; "Today" rule |
| `futures.voted` | `futures.active`, tap a Today checkbox | It fills and the count goes up; the drift score and the day's dot update |
| `futures.week` | `futures.active`, tap an earlier day in the strip | That day's list: kept (checked), Moved / Dropped tags, open ones tagged "Missed" in red; tap a later day: what's due with its bell time; chevrons (`path.week.previous` / `path.week.next`) page weeks |
| `futures.empty-direction` | `coach.empty`, Path tab then Two Futures tab | Path: "Your line starts with your first commitment." instead of the chart, "Nothing due today." Two Futures: fallback lines ask to write the vision / anti-vision in a reset; no "Your words" |
| `futures.two` | `futures.active`, Two Futures tab | "Two futures", "What you're working toward"; horizon pills; the map; NEW YOU (quoted vision, ★ identity) and OLD YOU (quoted refused life, gray) in small caps; YOUR WORDS (`futures.words`, "From your reset · N answers") folds open to the answers; YOUR PATH row (`path.open`) at the bottom |
| `futures.chart` | `futures.active`, Two Futures tab | 1 year / 5 years pills (`futures.horizon`); chart (`futures.chart`, no card) with the record line, the dotted line through the remaining jumps, the gray dashed autopilot line and the fill between |
| `futures.chart-horizon` | `futures.active`, tap "5 years" in `futures.horizon` | The chart reaches the destination and the dotted line flattens there |
| `futures.chart-empty` | `path.empty`, Two Futures tab | A sketch of the two lines with "Map my path" (`path.map`) on it; no horizon pills and no YOUR PATH section |

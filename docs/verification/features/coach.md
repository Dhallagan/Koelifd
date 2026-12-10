# Koe, the coach

Code: `Packages/KoelifeKit/Sources/FeatureCoach`, `Packages/KoelifeCore/Sources/Core/Coach.swift`, `Agenda.swift`, `CommitmentParser.swift`. Spec: 0001 §B.

| State | Seed | Must be true |
| --- | --- | --- |
| `coach.active` | `coach.active` | Morning briefing, check-ins as Koe bubbles ("Did you …?"); only the latest open one has chips: Done (ink, `checkin.done`), Tomorrow (`checkin.tomorrow`), Drop (`checkin.drop`), and a nudge for the phone rule (3 slips) |
| `coach.checkin.answered` | `coach.active`, tap `checkin.done` | Card collapses to a checked row with "N days in a row"; "You: Done" bubble and a coach reply |
| `coach.awaiting-reason` | `coach.active`, tap `checkin.tomorrow` | Coach asks "What got in the way?"; input placeholder changes; the next message is saved as a reason, no Tracking card |
| `coach.captured` | `coach.active`, type "call mom tomorrow" + `coach.send` | Tracking card "Call mom · By Thu Dec 3 · 6:00 PM" with `tracking.undo` |
| `coach.after-jump` | `coach.after-jump` | Koe's first message quotes the picks and names the first move's check-in time; Added card; "Go deeper: the full 1-day reset" card (`coach.deeper.card`) and "The full reset" (`coach.deeper`) in the Koe menu (`coach.more`, tap the orb and name) |
| `coach.empty` | `coach.empty` | Listening tile + "Brain dump to Koe." centered; input enabled; mic (`coach.braindump`) shown while the field is empty |
| `coach.braindump` | `coach.empty`, tap `coach.braindump` | Full screen: Listening tile, timer, words streaming into `braindump.transcript`; `braindump.done` and `braindump.cancel` |
| `coach.braindump.sorted` | `coach.braindump`, tap `braindump.done` | "Brain dump · m:ss" block, Reading tile, then Added card with `tracking.undo` and an "Also on your mind" message |
| `coach.no-ai` | `coach.no-ai` | Same as active; capture still works through the parser |
| `coach.thinking` | `coach.active`, send any message | "Reading" status tile (dark squircle, animating) with "Reading what you said" under the last message until Koe replies |
| `coach.waiting` | `coach.active`, answer every open card | The header (`coach.header`) reads "Koe · Back at <next check-in>" when a check-in is still due later today, "Watching" when nothing is left. No tile in the thread |
| `coach.header` | `coach.active` | A plain header (no system bar): a gray sphere orb, "Koe" and a status line on the left, which together open the Koe menu (`coach.more`); the drift capsule (`coach.drift`, "3 pts off autopilot", or "5 pts behind") on the right opens Path. The menu holds Koe (`coach.agent`), Commitments (`coach.commitments`), What your AI knows (`coach.aboutYou`) and, until it's done, The full reset (`coach.deeper`) |
| `coach.what-now` | `coach.active`, tap `coach.whatNow` | "What should I do now?" from you, then one short Koe line naming the open thing for today (a boss quest first, then overdue, then soonest), or "Nothing left today…". The button hides while typing, while Koe reads, and while Koe waits for a reason |
| `coach.checkin.swiped` | `coach.active`, swipe a card left past 96 pt | Card slides out; row tagged "Tomorrow, <time>"; same outcome as `checkin.tomorrow`. Swipe right = `checkin.done` |
| `coach.about-you` | `coach.about-you`, tap `coach.more` then `coach.aboutYou` | Sheet "What your AI knows" shows the import's parts (`about.sections`) with `about.redo` and `about.remove`; Redo shows the prompt and paste field again; saving posts "Updated what I know about you" in the thread; Forget returns the sheet to the prompt |
| `coach.commitments` | `coach.active`, tap `coach.more` then `coach.commitments` | Today with streaks, Later, Practices with Add buttons |

Note: evening review default is 8:30 PM, so at the seed clock (6:30 PM) the futures card isn't posted yet. To check it, change the seed clock or the review time.

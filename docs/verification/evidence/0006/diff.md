# 0006: what the phone shows vs the mock

## Re-check after `3a5ee4a`–`01f9d6a` (merge `b6d498b`)

Checked on 2026-12-10, in two ways:
- **Sample data, light mode:** `after-path.png`, `after-koe.png`, `after-two-futures.png`, `after-two-futures-bottom.png` and `side-by-side.png` in this folder.
- **Dylan's real data, dark and light mode:** Koe on the true iPhone 12 Pro size, Path and Two Futures on the iPhone 17 Pro. These are kept off the repo, in `~/Development/Koelifd-private-evidence/0006-real-data/`.

Tests: `swift test` for KoelifeCore 203/203 and `xcodebuild test` 13/13. The accessibility audit first failed on the pill (Dynamic Type capped, labels shrunk); fixed in `986a97b`.

✓ = fixed, ✗ = still different (with why), ~ = partly fixed.

### Every screen
- ✓ The composer is fully above the pill, and the pill hides with the keyboard (`9645329`).
- ✓ Side margins are wider now (about 24 pt vs 16 pt); lines no longer run edge to edge.
- ✓ Pill: medium-weight labels, a hairline edge, a lighter shadow. Labels wrap at very large text sizes instead of shrinking.
- ✓ Dark mode: selected controls (tab, Done chip, selected day, horizon pills, mic, Map my path) are a raised gray, not white (`01f9d6a`).
- ✗ The status bar is still the real system bar (Dynamic Island, green charging battery). Why: it's the device's, not ours.
- ✗ Titles are still about 10% larger than in the mock. Why: system large-title style; matching would mean a fixed size.
- ✓ When a page scrolls, content is cut off cleanly below the status bar; it no longer runs under the clock.

### Path
- ✓ The streak chip shows the 🔥 emoji, and "🔥 0" when the streak is 0 (it used to disappear).
- ✓ Slip days carry a label ("Tue slip"), the start is labelled "Left Nov 20", and the score reads "4 pts off autopilot".
- ✓ Behind autopilot (real data): the score label sits below the line, nothing strikes through it, and the start label is clear.
- ✓ Real data: to-do titles are clamped to 2 lines with "…". Three to-dos and both goal bars fit on screen without scrolling.
- ✓ Checkboxes have a bold black border, as in the mock. Only "Boss" is red; "Overdue" is grey.
- ~ The chart is shorter (about 290 px vs 325 px) but still taller than the mock's 245 px.
- ✗ Sample data: "Tue slip" sits on the red dots and the line, and the line runs through "Left Nov 20". Why: the labels are placed at the point without avoiding collisions.
- ✗ The goal label is cut off: "An angel investor" (sample data), and with real data a two-word fragment that doesn't make sense on its own. The goal bars show "Leave the job a…" (sample) and fragments or "…" with real data. Why: `shortTitle` cuts to the first few words, and for real goals that leaves a fragment. The mock's names are written short.
- ✗ The autopilot line is still flat with the sample data (the mock's slopes down to "Same desk at 45"). It slopes down with real data.
- ✗ There's no done or struck-through row and no "13 in a row". Why: nothing is done today in either dataset. Not checked on a day with a done item.
- ✗ The week row still has no black or half-filled dots. Why: no day in either dataset was kept or partly kept.

### Koe
- ✓ The orb is larger (about 64 px vs 46 px).
- ✓ The ••• menu is gone.
- ✓ The "Drop it" rows are gone.
- ✓ Real data: the chip fits on one line when behind autopilot (it used to wrap onto two).
- ✓ Real data: the "Continue the full 1-day reset" card is gone from the bottom.
- ✓ Real data: the status reads "Back at <time>". Time stamps between messages are back.
- ✗ Sample data: the status still says "Watching", because nothing is due later today. That's the intended state, but the mock only shows "Back at…".
- ✗ Messages are still long. Real data: the morning message is 6 lines and cut off with "…", and the check-in is 6 lines because it quotes the to-do's full title, not its short one. Sample data: the slip nudge is 6 lines and quotes the old-you sentence in full. Why: message wording uses the full title in check-ins and nudges.
- ✗ Real data: an "Interrupt" question from the reset sits at the top of the thread. It isn't in the mock.
- ✗ There's no reply bubble from you on the right. Why: neither dataset has a reply on screen.

### Two Futures
- ✓ Horizon chips: "1 year" / "5 years" only.
- ✓ The star is filled black. Quotes have no quote marks, and real data reads in the first person where it can (the identity line). Old you has a hollow ring.
- ✓ No path mapped (real data): there's a chart now (your line, autopilot, the goal) with a "+ Map my path" button over it, instead of an empty screen. The New you and Old you sections sit below.
- ✓ The "Your Path" row no longer slides under the pill.
- ~ The map is still busy with the sample data: 4 jump squares with 2 labels, both cut off or overlapping the dotted line ("Save a $25k investing…", "Build your own deal…"). Squares are smaller than the mock's.
- ✗ Real data: the New you and Old you sentences are still in the second person ("You want…", "You could…"). Why: that's how they're stored. Only the identity line was rewritten.
- ✗ The "Your Path" section is still there with the sample data; the mock has no such section.
- ✗ The chart still starts with a step, not a smooth "Write daily" line, with the sample data.

### Remaining, in the order you'd notice them on the phone
1. Long Koe messages: check-ins and nudges quote full titles. Use `shortTitle` in those messages, and keep briefings to one sentence.
2. Goal names cut to fragments. The agent should write short goal names; `shortTitle`'s cut by word count isn't enough.
3. Chart labels that collide with the line (slip label, start label) and jump labels that get cut off on Two Futures.
4. New you / Old you stored in the second person.
5. Large text: at the largest accessibility size, "What should I do now?" is cut off. `b863c76` fixes the Koe header; I haven't re-checked the rest.

---

## Before (`8095218`, the build on the phone)

## What was captured, and how

- **Build:** `8095218`, the commit installed on Dylan's iPhone 12 Pro on 2026-12-10. The branch has moved on since (`9645329` lifts Koe's composer above the pill), but this is what the phone shows.
- **Real device:** no screenshot. No screenshot tool for the device is installed (`pymobiledevice3`, `idevicescreenshot`). `devicectl` lists "View Device Screen", but no app on the Mac opens it. iPhone Mirroring needs a permission grant that wasn't given. The phone's dark/light setting and text size could not be read, so everything here is **light mode, default text size**.
- **Device size:** I made an iPhone 12 Pro simulator (390×844 pt). I wasn't allowed to tap in it, so I could only capture Koe there. The Path and Two Futures screenshots come from the iPhone 17 Pro simulator (402×874 pt, 3% wider). Layout is the same apart from those 12 pt.
- **Data:** the screenshots in this folder use the `futures.active` sample data, not Dylan's. The repo is public, and his real data holds personal goals. I copied the phone's `life.json` and took real-data screenshots too, but they stay on the Mac, outside the repo, in `~/Development/Koelifd-private-evidence/0006-real-data/`. The **Real data** sections below describe what they show without quoting it.
- **Files:** `compare-path.png`, `compare-koe.png` and `compare-two-futures.png` put the mock (left) next to the app (right), both scaled to 1300 px tall. Pixel figures below are in those images; both sides are 1300 px tall, and one app point is about 1.49 px there. `path.png`, `koe.png`, `two-futures.png` and `two-futures-scrolled.png` are the app screenshots alone.

## Every screen

1. **No phone frame in the app, and a status-bar mismatch.** The mock draws a simplified status bar (time; three dots and a battery). The app shows the real Dynamic Island, signal, wifi and a green charging battery. The green is the only saturated colour on screen apart from red.
2. **The app's background is warmer and darker** than the mock's paper. The mock's screen is about #EEEBE6; the app's ground is about #EBE9E5, close but slightly grey. Cards in the app (#F9F8F6) stand out from the ground more than the mock's cards (#F4F2EE).
3. **Page titles are bigger and heavier.** "Your path" / "Two futures" cap height is about 46 px in the mock and about 52 px in the app. Both are heavy, but the app's large title is tighter and blacker. The subtitle below is the same size in both (about 22 px), but the app's is lighter grey.
4. **The title starts lower.** Its baseline is at about y 160 in the mock and y 175 in the app, so every app screen starts about 15 px further down.
5. **Tab bar (pill):** same layout (text only, solid black on the selected tab). Differences:
   - The app's pill is about 380 px wide vs 385 px in the mock, and sits at y 1225 in both.
   - The app's labels are semibold 22 px; the mock's are medium 20 px. The app's unselected labels are lighter grey (#8E8E8E vs #6E6E6E).
   - The app's pill shadow is softer and wider; the mock's pill has a 1 px hairline edge and almost no shadow.
6. **Side margins.** The mock's content margin is about 46 px from the screen edge (scaled); the app's is about 24 px (16 pt). App content runs wider, nearly to the edges, so lines are longer and everything feels denser.

## Path

| | Mock | App (`8095218`, sample data) |
| --- | --- | --- |
| Streak chip | 🔥 emoji, "4", chip about 78×44 px | Red SF Symbol flame, "11", chip about 80×44 px, a slightly redder tint |
| Subtitle | "On the new line 6 of 7 days" | "On the new line 3 of 7 days" (data) |
| Chart height | About 245 px (y 225–470) | About 325 px (y 240–565): 33% taller |
| Chart shape | A gentle line that leaves the dashed autopilot line and rises slowly; the dashed line **slopes down** to "Same desk at 45" | A sharp up-down zigzag; the autopilot line is **flat** and labelled just "Autopilot" |
| Slip label | "Sun slip" in red above the red dot | No labels on any red dot |
| Start label | "Left Dec 2", small grey | "You left Nov 20", bold black, overlapping the start ring |
| Score label | "27 pts off autopilot", bold, beside a short vertical tick at today | "+4 off autopilot", bold, below today's dot; no tick, no "pts" |
| Goal label | "Own studio", bold, fits | "An angel investor…", cut off |
| Fill | Light grey fill only between the line and autopilot, fading to the right | A flat grey fill under the whole line, darker |
| Month row | "DECEMBER" with small ‹ › (about 12 px) together on the right | ‹ and › are 22 px chevrons, about 80 px apart |
| Week row | Day dots: black filled (kept), half-filled (partly kept), hollow (future) | Only red and hollow dots; no black or half dots |
| Selected day | Black rounded rectangle about 62×106 px | Black rounded rectangle about 78×88 px: wider and shorter |
| To-dos | A done item first (black filled box, struck-through grey title, "13 in a row") | No done item and no streak text |
| To-do title | 26 px medium | 26 px semibold; heavier than the mock |
| To-do checkbox | 32 px, 3 px black border, rounded square | 30 px, 2 px light grey border: much lighter |
| Meta line | "6:00 PM · Boss · 9 days" | "6:00 PM · Overdue · Boss": the red "Overdue" adds weight |
| Row dividers | Hairlines between to-dos | Same |
| Goal bars | Short names ("Leave the job", "Ship the beta"); thick black bar about 8 px tall | Cut-off names ("Leave the job…", "Publish 4…"); bar about 6 px |
| Below the bars | Empty paper | Empty paper |

## Koe

| | Mock | App (`8095218`, sample data) |
| --- | --- | --- |
| Header orb | 70 px sphere with a black ring | 46 px sphere with a black ring: 35% smaller |
| Status | "Back at 6:00 PM" | "Watching" |
| Chip | "27 pts off autopilot", medium | "4 pts off autopilot", semibold |
| ••• menu | None | Present, top right |
| Header divider | Hairline under the header | Hairline under the header (same) |
| Time stamps | "9:00 AM" and "6:00 PM" centred grey between messages | None visible in this part of the thread |
| Bubble width | About 420 of 520 px (about 80%) | Up to 480 of 560 px (about 86%) |
| Bubble text | 22 px regular, 3–4 short lines total per screen | 22 px regular; one bubble has 6 lines |
| Message length | One short sentence each | Long; one repeats the old-you quote in full |
| Your reply | Black bubble on the right ("portfolio isn't ready") | None in the sample data; no right-hand bubble on screen |
| Quick replies | Two small chips (Deal / Smaller), about 44 px tall, inside the last bubble | Three chips (Done / Tomorrow / Drop), about 44 px tall, inside the last bubble |
| Loose rows | None | Two "☒ Drop it" rows between bubbles, grey, left-aligned |
| Empty space | About 170 px of empty paper above the button | None; the thread fills the screen |
| "What should I do now?" | 84 px tall, 2 px black outline, y 962–1046 | 64 px tall, 2 px outline, y 1096–1158: shorter |
| Composer | Field and mic on their own row, y 1075–1155; mic 92 px | **The pill covers the field.** The field (y 1195–1255) and the pill (y 1187–1262) share a row; only "Talk to" shows. The mic is 72 px. |
| Pill | Its own row at the bottom | Overlaps the composer (fixed after this build, in `9645329`) |

## Two Futures

| | Mock | App (`8095218`, sample data) |
| --- | --- | --- |
| Horizon chips | "1 year" / "5 years", 46 px tall, 20 px text | Same labels, 44 px tall, 22 px text, slightly wider |
| Chart height | About 270 px (y 285–555) | About 390 px (y 300–690): 44% taller |
| Chart start | A smooth line from the left edge to today, with a "Write daily" dot and label | A flat line, then a near-vertical jump to today with an unlabelled black square |
| "Today" label | Small caps "TODAY", grey | "Today", bold black |
| Jump markers | Open squares 18 px, black 3 px outline, labels on the line | Open squares 14 px, 2 px outline; labels sit **on** the dotted line, overlapping it |
| Jump labels | 2 labels ("Ship the beta", "10 paying users") + goal "Own studio" | 2 labels, both cut off or overlapping ("Save a $25k investing…", "Join a syndicate") + goal "Build your own deal…" (cut off). One square has no label. |
| Goal end | A black square at the top right, where the line ends | A black square at about 60% across, then a flat dotted line to the edge |
| Autopilot line | Slopes down to a hollow ring at the bottom right, with "Autopilot" just above it | Nearly flat, with "Autopilot" above the right end |
| Fill | Light grey wedge between the line and autopilot, right of today only | The same wedge, but taller and darker |
| New you | Section label with a filled dot, 18 px small caps; quote 24 px semibold, 2 lines | The same structure; quote 24 px semibold, 2 lines (data differs) |
| Identity line | ★ filled black star | ☆ outline grey star |
| Old you | A ○ marker, 2-line quote, 26 px semibold, grey | A dashed ○ marker, 1-line quote (sample data is short) |
| Your words | "From your reset, Dec 2 · 14 answers ›", the chevron inline | "From your reset · 5 answers" with the chevron at the far right |
| Your Path section | None | "YOUR PATH" + a progress-pie row; the row sits under the pill and is cut off at the bottom |
| Under the pill | Empty paper | Content scrolls behind the pill |
| Dividers | Hairlines between sections | Same |

## Real data (Dylan's phone; screenshots kept off the repo)

What the real data changes, beyond the sample data:

- **Path to-dos are paragraphs.** Each to-do title runs 5–6 lines of 26 px semibold text, so a single to-do is about 310 px tall. One to-do fills the space the mock gives to three. Only two fit on screen, and the goal bars are pushed below the pill.
- **The Path chart falls apart when you're behind.** The score is negative (behind autopilot), so the projected dotted line slopes **down** to the goal. The goal ends up bottom right, with its label cut off. The score label is struck through by the dashed autopilot line, and the "You left <date>" label is overlapped by the line and dots. The mock only shows the ahead case.
- **The streak chip is missing**, because the streak is 0. The title row has nothing on the right.
- **Koe messages are very long.** The morning briefing is a single 12-line bubble, and it quotes a long to-do title and a long identity sentence. The check-in bubble is 6 lines plus chips.
- **The Koe chip wraps** onto two lines ("-5 pts off / autopilot"), so it's taller than the orb. It shows a minus sign.
- **Koe shows a "Continue the full 1-day reset" card** (sun icon, bold title, 2 grey lines, a grey rounded box about 125 px tall) right above "What should I do now?". It's not in the mock.
- **Koe's status says "Back at 6:00 PM"** here, matching the mock; the sample data shows "Watching".
- **Two Futures has no map at all.** No path has been mapped, so there's no horizon switch, no chart and no Your Words row. You see New you, Old you, then "YOUR PATH: Where do you want to be? Koe maps the jumps to get there." and "+ Map my path". About 55% of the screen is empty paper.
- **The New you quote reads oddly.** It's written in the second person ("You want to…"), shown inside quote marks as if in your own words. The identity line under it is first person.
- **The Old you quote** is also written in the second person.

## What would close the gap, roughly in order of what you notice first

1. On the phone: Koe's composer is covered by the pill (fixed on the branch in `9645329`, not yet installed).
2. Long to-do titles and long messages. The mock assumes short titles ("Portfolio case study, 30 min"). Either the agent writes short titles, or rows clamp to 2 lines.
3. The behind-autopilot case on Path (labels collide and the projection points down) and the empty-path case on Two Futures (no map). Neither state is in the mock.
4. Chart proportions: the app's charts are 33–44% taller than the mock's and use bolder labels.
5. Weights and sizes: semibold to-do titles, lighter checkboxes, a smaller orb, a 64 px vs 84 px "What should I do now?" button, wider margins.
6. Copy: "Watching", the ••• menu, "Overdue" tags, "+4 off autopilot" without "pts", the outline star, second-person quotes.

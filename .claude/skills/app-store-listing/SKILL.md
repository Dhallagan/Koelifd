---
name: app-store-listing
description: Prepare Koelife's App Store presence — name, subtitle, description, keywords, promotional text, What's New, screenshots generated from seeded simulator states, privacy labels, age rating and an App Review Guidelines pre-check — stored as fastlane metadata. Use before the first App Store submission and when a release changes what the listing should say.
---

# App Store listing

All listing content lives in `fastlane/metadata/en-US/` (deliver format) so it is reviewed in PRs like code. Uploading or submitting needs Dylan's approval (see `/testflight-release`).

## Copy

| File | Limit | Notes |
| --- | --- | --- |
| `name.txt` | 30 | Brand first |
| `subtitle.txt` | 30 | The promise, e.g. "Design your life in one day" |
| `promotional_text.txt` | 170 | Editable without review; use for current focus |
| `description.txt` | 4,000 | First 3 lines matter most; plain language; privacy promise |
| `keywords.txt` | 100 | Comma-separated, no spaces, no competitor names or trademarks |
| `release_notes.txt` | 4,000 | User-facing changes only |

Don't use "Dan Koe" in the name, subtitle or keywords without written permission; credit the inspiration in the description only if permitted.

## Screenshots

Generate from the state map so they're reproducible: pick 5–6 hero states (e.g. `reset.intro.p1`, `reset.morning.q3`, `reset.evening.game.valid`, `reset.summary`, `home.today`), seed realistic fixture content, then `scripts/sim launch <state> && scripts/sim screenshot store-<n>` on the required device sizes (6.9" iPhone at minimum). Light mode, no debug UI. Add captions in `fastlane/screenshots/captions.md`.

## Guidelines pre-check

- 1.4.1/5.1: no medical or therapeutic claims ("not a substitute for professional help" in the description if reflection content touches mental health).
- 5.1.1: privacy policy URL, data collection matches labels, account deletion if accounts ever exist.
- 2.1: no placeholder content, no crashes on the reviewer's path (run `/sim-testers first-timer`).
- 4.0: native design, not a web wrapper.
- AI features: disclose generated content; reviewer notes explain on-device model use.

Write reviewer notes in `fastlane/metadata/review_information/notes.txt`.

# Koe's server (Vercel)

Koe's always-on half (ADR 0004). The phone keeps all of Koe's state; this server only:

- **Pushes Koe's messages while the app is closed** (`api/koe/heartbeat`, every 15 minutes): interrupts, the Sunday boss-fight review, the silence check and rule checks, already worded on the phone. Each message is sent once.
- **Wakes the phone every 3 hours in waking hours** (a silent push) so Koe's runtime runs there: signals, dreaming and rewording.
- **Lets Claude word Koe's messages** (`api/koe/write`) without an API key in the app.

The phone sends (`api/koe/sync`) its push token, time zone, quiet hours and the next 3 days of Koe's messages. Never commitments, journal answers, slip reasons, memory or the thread.

## What you need

| What | Where it comes from | Env var |
| --- | --- | --- |
| Vercel account and project | vercel.com, import this repo with **Root Directory** `server` | — |
| Upstash Redis | Vercel dashboard → Storage → Marketplace → Upstash for Redis → connect to the project | `KV_REST_API_URL`, `KV_REST_API_TOKEN` (set for you) |
| App token | `openssl rand -hex 32` | `APP_TOKEN` (same value as `KOELIFE_SERVER_TOKEN` in the app) |
| Schedule secret | `openssl rand -hex 32` | `CRON_SECRET` |
| Anthropic API key | Claude Console, with a monthly spend limit | `ANTHROPIC_API_KEY` |
| APNs auth key (.p8) | developer.apple.com → Keys → + → Apple Push Notifications service | `APNS_KEY` (file contents or base64), `APNS_KEY_ID` |
| Team ID | developer.apple.com → Membership | `APNS_TEAM_ID` |
| Bundle ID | `app.koelife.Koelife` | `APNS_BUNDLE_ID` |

Also on developer.apple.com: Identifiers → `app.koelife.Koelife` → enable **Push Notifications**, then regenerate the App Store profile (`bundle exec fastlane match appstore --force` without `readonly`).

## Deploy

```bash
cd server
npm install
npx vercel link            # pick or create the project; set Root Directory to server
npx vercel env add APP_TOKEN production   # and the rest from the table
npx vercel deploy --prod   # prints https://<project>.vercel.app
```

The 15-minute heartbeat uses **Vercel Schedules** (beta, `schedules` in `vercel.json`; Hobby allows every 15 minutes). If the deploy fails because Schedules isn't enabled for your team, replace the `schedules` block with `"crons": [{ "path": "/api/koe/heartbeat", "schedule": "*/15 * * * *" }]`, which needs the Pro plan (Hobby crons run once a day).

## Point the app at it

In `App/Config/Secrets.local.xcconfig`:

```
KOELIFE_SERVER_HOST = <project>.vercel.app
KOELIFE_SERVER_TOKEN = <APP_TOKEN>
KOELIFE_ENTITLEMENTS = App/Koelife.entitlements
```

Then `xcodegen generate`, build, and open Koe's settings (the radio icon in the coach): Delivery says "Koe's server" once the phone has synced.

## Check it

```bash
npm run typecheck && npm test
curl -s -X POST https://<project>.vercel.app/api/koe/write \
  -H "Authorization: Bearer <APP_TOKEN>" -H "content-type: application/json" \
  -d '{"job":"silence","draft":"Two quiet days. You wrote: \"A desk job I resent\". Still true?","person":{"stakes":"A desk job I resent"}}'
```

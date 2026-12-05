# Koelife proxy

A Cloudflare Worker that holds the Anthropic API key, so the app never ships one (ADR 0003). It maps Your Path with Claude and web search: `POST /v1/path`.

## Deploy (once, about 5 minutes)

You need Node 20+, a free Cloudflare account and an Anthropic API key from the Claude Console (set a monthly spend limit there).

```bash
cd proxy
npm install
npx wrangler login                        # opens the browser to sign in to Cloudflare
npx wrangler secret put ANTHROPIC_API_KEY # paste the key when asked
openssl rand -hex 32                      # make an app token, copy it
npx wrangler secret put APP_TOKEN         # paste that token
npx wrangler deploy                       # prints https://koelife-proxy.<you>.workers.dev
```

Then point the app at it. Create `App/Config/Secrets.local.xcconfig` (git-ignored) with the host only, without `https://`:

```
KOELIFE_PROXY_HOST = koelife-proxy.<you>.workers.dev
KOELIFE_PROXY_TOKEN = <the same app token>
```

Run `xcodegen generate` and build. The Your Path editor now says what Map it sends to Claude.

## Check it

```bash
curl -s https://koelife-proxy.<you>.workers.dev/v1/path \
  -H "Authorization: Bearer <app token>" -H "content-type: application/json" \
  -d '{"destination":"CTO at a hedge fund","startingPoint":"Senior engineer at a startup","context":""}'
```

## Develop

`npm run typecheck`, and `npx wrangler dev` with a `.dev.vars` file (git-ignored) holding `ANTHROPIC_API_KEY=` and `APP_TOKEN=`.

Rotate a leaked app token with `npx wrangler secret put APP_TOKEN` plus a new build. Rotate the API key in the Console, then run `wrangler secret put` again.

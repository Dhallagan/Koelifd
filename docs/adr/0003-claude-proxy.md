# ADR 0003: Claude through our own proxy for Your Path

Date: 2026-12-05 · Status: accepted

## Context

Your Path mapped jumps with Apple's on-device model or a fixed template. The on-device model is often off (no Apple Intelligence, older iPhones), knows little about real careers, and can't look anything up, so maps for goals like "Hedge fund systems CTO" came out generic. Dylan asked for a model like Claude that can search how people actually made the move. CLAUDE.md forbids shipping an API key in the app.

## Decision

- **A small Cloudflare Worker in `proxy/`** holds the Anthropic key as a Worker secret. It exposes one narrow endpoint, `POST /v1/path`, with the prompt fixed on the server, so the endpoint can only map career paths.
- **Model and tools.** It calls `claude-opus-5-5` (adaptive thinking, effort `medium`) with the web search tool (`web_search_20260318`, at most 5 searches), and it continues on `pause_turn`. Server-side fallbacks are on, so an overloaded model doesn't fail the request. The reply keeps the app's JUMP / WHY / FIRST format, so `PathAgent.parse` is unchanged.
- **App side.** `AgentKit.ClaudeProxyPathMapper` implements a new `RemotePathMapping` protocol. `PathAgent` tries the remote first, then falls back to the on-device model, then the template. `LifeStore.pathAIAvailable` is kept separate from `aiAvailable`, so the on-device-only plan and capture agents aren't affected.
- **Config.** The host and app token come from `App/Config/Secrets.local.xcconfig` (git-ignored) through Info.plist keys. With none set, the app behaves exactly as before.
- **Data sent.** The app sends only what mapping needs, and only when AI help is on:
  - the destination,
  - the starting point,
  - the vision, identity and year-goal lines.

  The path editor says this in a footer (`path.claude-note`) before the person taps Map it. Commitments, the coach thread, journal answers and the anti-vision are never sent.

## Consequences

- **Better maps.** Paths are grounded in real moves and work on any iPhone with a network connection. A map takes longer (up to about 90 s with searches), so the app's remote timeout is 90 s.
- **Costs money per map.** Set a monthly spend limit on the Anthropic key in the Claude Console.
- **The app token isn't secret from a determined attacker.** It ships in the binary. The narrow endpoint, field length caps and search limit bound the abuse to career-path maps, and the key can be rotated without an app update. Before a public release:
  - add Cloudflare rate limiting per IP,
  - move to App Attest (DeviceCheck) instead of a shared token.
- **Privacy labels.** Before a public release, the App Store privacy labels and the welcome copy must mention that path text goes to Anthropic. The welcome now says answers are "stored only on this iPhone", which stays true.
- **Other agents.** The plan, capture and coach agents can move to the same proxy later, each with its own endpoint and fixed prompt.

## Amendment (2026-12-05): direct key for now

Dylan chose to skip deploying the proxy for now and put his Anthropic key in the app, to get a TestFlight build out quickly. `AnthropicDirectPathMapper` calls the Claude API directly with `KOELIFE_ANTHROPIC_KEY` from the git-ignored `App/Config/Secrets.local.xcconfig`. It's used only when no proxy host is set. This departs from the CLAUDE.md rule "never ship an API key in the app binary" on Dylan's explicit instruction, under these limits:

- The key never goes in git.
- Builds that carry it are for internal TestFlight testers only (Dylan).
- Anyone with the build can extract the key. Set a low monthly spend limit on it in the Claude Console.
- Before adding external testers or submitting to the App Store:
  1. Deploy the proxy.
  2. Set the proxy host.
  3. Remove the key from Secrets.local.xcconfig.
  4. Revoke the old key in the Console.

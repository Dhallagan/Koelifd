---
name: privacy-security-review
description: Review Koelife for privacy and security before a release or after any change touching personal data, storage, networking, notifications, logging or the AI layer — privacy manifest, App Store privacy labels, data protection, Keychain, logs, LLM data minimisation and prompt-injection safety. Use before every TestFlight/App Store submission and for any data-related PR.
---

# Privacy and security review

Koelife holds people's most personal writing. Treat it like health data.

## Checklist

**Data at rest**
- [ ] SwiftData store uses file protection `.completeUntilFirstUserAuthentication` or stronger; journal content never goes to `UserDefaults`.
- [ ] Secrets/tokens only in Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
- [ ] Backups: decide and document whether the store is excluded from iCloud backup.

**Data in motion**
- [ ] No network calls except those listed in `docs/adr/`; ATS on; no third-party SDKs that phone home.
- [ ] AI: on-device by default; any remote call goes through our proxy, is opt-in, sends only the current entry, and is disclosed in the UI.
- [ ] Prompt injection: user text is passed as content, never concatenated into system instructions; agent tools that write data require user confirmation.

**Surfaces that leak**
- [ ] Notifications show questions only, never answers.
- [ ] Logs use `Logger` with `privacy: .private` for any user data; no `print`.
- [ ] App switcher snapshot: consider a privacy blur on backgrounding (setting).
- [ ] Screenshots/sharing only on explicit user action.

**Declarations**
- [ ] `PrivacyInfo.xcprivacy`: required-reason APIs (UserDefaults, file timestamps, system boot time, disk space) with correct reason codes; tracking `false`.
- [ ] App Store Connect privacy labels match reality (draft them in `fastlane/metadata/privacy.md`).
- [ ] Permission prompts have clear purpose strings and the app works when they're denied.

## Output

Findings as blocker / should-fix / note with file:line, then an updated privacy label draft. Blockers stop the release.

---
name: testflight-release
description: Prepare and ship a Koelife build to TestFlight or the App Store with fastlane (version bump, changelog, signing via match, privacy manifest and metadata checks). Use only when the user asks to cut a release, ship to TestFlight, or set up release automation.
argument-hint: "[beta | release] [version]"
---

# Ship to TestFlight

Uploading a build is outward-facing and can't be undone. **Do the preparation freely, but get explicit approval in the conversation before running any lane that uploads, submits, or changes signing.**

## Preconditions

- On `main` (or a `release/x.y` branch), clean tree, CI green on the commit.
- Running on macOS with Xcode and `bundle install` done. On a Linux cloud session, prepare the release PR only; the upload runs on a Mac (Remote Control) or the `release` GitHub workflow.
- Secrets come from the environment, never the repo: `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_CONTENT` (base64 `.p8`), `MATCH_PASSWORD`, `MATCH_GIT_URL`.

## Checklist

1. **Version:** marketing version (`MARKETING_VERSION` in `project.yml`) follows semver; build number is set by fastlane from the latest TestFlight build + 1.
2. **Changelog:** write `fastlane/changelog.txt` (TestFlight "What to Test") from merged PRs since the last tag: `git log --oneline <last-tag>..HEAD`. User-facing language, no PR numbers.
3. **Privacy:** `App/PrivacyInfo.xcprivacy` lists every required-reason API used and data collected; App Store privacy answers still match (especially anything sent to an LLM provider).
4. **Quality gates:** `swiftlint --strict`, package tests, app tests, and accessibility audits pass on the release commit.
5. **Assets:** app icon and launch screen present; no debug menus or `-ui-testing` paths reachable in Release.
6. **Ask for approval**, stating the version, build, lane, and changelog.
7. Run `bundle exec fastlane beta` (TestFlight) or `bundle exec fastlane release` (App Store submission).
8. Tag: `git tag v<version>-<build> && git push origin v<version>-<build>`.
9. Report the build number, the TestFlight processing status, and anything left for a human (export compliance, review notes).

## Fastfile shape

The scaffold's `fastlane/Fastfile` has these lanes:
- `tests`: run package and app tests (safe, no approval needed).
- `beta`: `app_store_connect_api_key` → `match(type: "appstore", readonly: true)` → `increment_build_number(latest_testflight_build_number + 1)` → `build_app` → `upload_to_testflight(changelog:)`.
- `release`: same build, then `upload_to_app_store(submit_for_review: false)` so a human presses submit.

Never run `match` with `readonly: false`, `nuke`, or anything that revokes certificates.

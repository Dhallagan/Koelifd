---
name: ios-accessibility
description: Audit and fix accessibility in Koelife SwiftUI screens (VoiceOver labels and order, Dynamic Type, contrast, Reduce Motion, hit targets, automated XCUITest accessibility audits). Use when building or reviewing any UI, before shipping a feature, or when asked about accessibility.
argument-hint: "[screen or feature]"
---

# Accessibility pass

Accessibility is part of done, not a later polish step. Audit each screen the change touches.

## 1. Read the code for these issues

| Area | Check | Fix |
| --- | --- | --- |
| Labels | Icon-only buttons and images have meaningful labels | `.accessibilityLabel("Add goal")`; decorative images `Image(decorative:)` or `.accessibilityHidden(true)` |
| Grouping | Rows read as one sentence, not five fragments | `.accessibilityElement(children: .combine)` or a custom label |
| Values & hints | Progress, toggles, streaks expose state | `.accessibilityValue("3 of 5 done")`, hints only when the action isn't obvious |
| Traits | Custom tappables are buttons; section titles are headers | Use `Button`; `.accessibilityAddTraits(.isHeader)` |
| Custom actions | Swipe-only actions are reachable | `.accessibilityAction(named: "Complete") { ... }` |
| Dynamic Type | Text uses text styles; layouts survive `accessibility5` | `.font(.body)`, `ViewThatFits`, switch HStack→VStack with `dynamicTypeSize.isAccessibilitySize`, `@ScaledMetric` for sizes |
| Contrast | Text ≥ 4.5:1 (3:1 for large), not color-only meaning | DesignSystem semantic colors; add icons/text alongside color |
| Transparency | Custom glass and translucent surfaces stay readable with Reduce Transparency and Increase Contrast | Check contrast with both on; use system materials so they adapt |
| Motion | Custom animations respect Reduce Motion | `@Environment(\.accessibilityReduceMotion)`; cross-fade instead |
| Hit targets | At least 44×44 pt | `.frame(minWidth: 44, minHeight: 44)` or `.contentShape` |
| Focus | Sheets/alerts move focus sensibly; new content is announced | `@AccessibilityFocusState`, `AccessibilityNotification.Announcement("Saved").post()` |
| Agent output | Streaming text doesn't spam VoiceOver | Announce once when the response completes |

## 2. Check previews

Every new screen has previews with `.dynamicTypeSize(.accessibility3)` and dark mode. Look for truncation, overlap, and clipped buttons.

## 3. Automated audit (macOS)

Add or update an audit in `UITests/AccessibilityAuditTests.swift`:

```swift
@MainActor
func testTodayScreenAudit() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-ui-testing"]
    app.launch()
    app.tabBars.buttons["tab.today"].tap()
    try app.performAccessibilityAudit()
}
```

If an issue is a known false positive, filter it in the audit's issue handler with a comment explaining why. Never filter a whole category.

## 4. Manual spot check (when a Mac and simulator are available)

Accessibility Inspector (Xcode → Open Developer Tool) against the simulator: run Audit, then step through with the VoiceOver simulation to confirm reading order. Simulator settings: `xcrun simctl ui booted content_size accessibility-extra-extra-extra-large`.

## Output

A short list per screen: issue, severity (blocks VoiceOver use / degrades / polish), file:line, and the fix applied. Fix blockers and degraders in the same PR.

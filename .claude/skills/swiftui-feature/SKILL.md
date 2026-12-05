---
name: swiftui-feature
description: Implement a SwiftUI feature in the Koelife app following its architecture (feature module, @Observable model, injected protocol dependencies, SwiftData behind repositories, Swift 6 concurrency, previews for every state). Use whenever writing or changing app code, screens, models or the AgentKit layer.
argument-hint: "[plan path or task]"
paths:
  - "App/**"
  - "Packages/**/*.swift"
---

# Implement a SwiftUI feature

Follow the plan in `docs/plans/` and the design in `docs/design/` if there are ones. Build what the design says; if it can't be built as written, tell the `ui-designer` instead of improvising. Work task by task; after each task the package builds and its tests pass.

## Feature module pattern

```swift
// Packages/KoelifeKit/Sources/FeatureToday/TodayModel.swift
import Core
import Observation

@MainActor
@Observable
public final class TodayModel {
    public enum State: Equatable { case idle, loading, loaded([FocusItem]), failed(String) }

    public private(set) var state: State = .idle

    private let repository: any FocusRepository
    private let clock: any DateProviding

    public init(repository: any FocusRepository, clock: any DateProviding) {
        self.repository = repository
        self.clock = clock
    }

    public func load() async {
        state = .loading
        do {
            state = .loaded(try await repository.items(on: clock.now))
        } catch {
            state = .failed(String(localized: "Couldn't load today's focus."))
        }
    }
}
```

```swift
// TodayView.swift
import SwiftUI
import DesignSystem

public struct TodayView: View {
    @State private var model: TodayModel
    public init(model: TodayModel) { _model = State(initialValue: model) }

    public var body: some View {
        content
            .navigationTitle("Today")
            .task { await model.load() }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle, .loading: ProgressView()
        case .loaded(let items) where items.isEmpty:
            ContentUnavailableView("Nothing planned", systemImage: "sun.max",
                                   description: Text("Pick one thing that matters today."))
        case .loaded(let items): List(items) { FocusRow(item: $0) }
        case .failed(let message):
            ContentUnavailableView { Label("Something went wrong", systemImage: "exclamationmark.triangle") }
                description: { Text(message) }
                actions: { Button("Try again") { Task { await model.load() } } }
        }
    }
}

#Preview("Loaded") { NavigationStack { TodayView(model: .preview(.loaded(.samples))) } }
#Preview("Empty") { NavigationStack { TodayView(model: .preview(.loaded([]))) } }
#Preview("Error") { NavigationStack { TodayView(model: .preview(.failed("Offline"))) } }
#Preview("XXL type", traits: .sizeThatFitsLayout) {
    TodayView(model: .preview(.loaded(.samples))).dynamicTypeSize(.accessibility3)
}
```

## Rules

**State and data flow**
- `@State` for view-local values and for owning a model; pass models down as plain properties or `@Bindable` when children need bindings. Use `@Environment` for app-wide services only.
- Views are dumb: no `async` work in `body`, no repository or network calls. Kick off work with `.task {}` / `.task(id:)` (auto-cancels) and call model intents.
- Keep `body` small; extract subviews as `struct`s (not functions returning `some View`) once a view passes ~60 lines.

**Concurrency (Swift 6)**
- Models are `@MainActor`. Domain types in `Core` are `Sendable` value types.
- Heavy work goes into an `actor` or a `nonisolated` async function, never on the main actor.
- Use `Task` only at the UI edge; keep a handle and cancel it if the work can outlive the view. No `Task.detached` without a reason in a comment.

**Persistence**
- SwiftData `@Model` classes live only in `Persistence`. Map them to `Core` value types at the repository boundary.
- Tests use `ModelConfiguration(isStoredInMemoryOnly: true)`.
- Schema changes need a `VersionedSchema` + `SchemaMigrationPlan` entry. Never change a shipped model in place.

**AgentKit (LLM features)**
- Features depend on `protocol LanguageModelProvider` and tool protocols, never on a concrete SDK.
- Prompts are versioned constants in `AgentKit/Prompts`, with tests asserting their key instructions.
- Tool calls that change user data or reach outside the app require explicit user confirmation in the UI.
- Always stream or show progress; always have a non-LLM fallback path and a timeout.
- Strip what the model doesn't need before sending. API keys stay on the backend proxy.

**UI quality**
- Use `DesignSystem` tokens for color, spacing and type. Support light/dark and Dynamic Type through accessibility sizes; never fixed font sizes.
- Use semantic system components (`List`, `Form`, `NavigationStack`, `ContentUnavailableView`, `Label`).
- Liquid Glass: let system bars, toolbars, tab bars and sheets provide it. Don't add custom backgrounds to them. Custom glass (`.glassEffect()`, `.buttonStyle(.glass)` / `.glassProminent`) only on floating controls, grouped in a `GlassEffectContainer`; never on content, never glass on glass.
- Respect `accessibilityReduceMotion` for custom animation.
- Every user-facing string is localizable (`Text("...")`, `String(localized:)`) and lands in `Localizable.xcstrings`.
- Log with `Logger(subsystem: "app.koelife", category: "...")`, never `print`. Never log personal content.

## After each task

1. Add or update tests (see `/ios-testing`).
2. Build and test (see `/ios-build`). If you are on Linux, at least run `swift build`/`swift test` for Linux-safe targets and record what still needs macOS.
3. Commit with a message that says what and why.

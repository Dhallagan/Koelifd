import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Stakes, win, mission and the month's boss fight with its quests.
struct KoeGameSection: View {
    let store: LifeStore
    @State private var newBoss = ""
    @State private var newBossEnd = Date.now

    private var game: Game {
        store.state.koe.game
    }

    var body: some View {
        Section {
            field("Refuse (anti-vision in one line)", \.stakes)
            field("Win (vision in one line)", \.win)
            field("Year mission", \.mission)
        } header: {
            Text("The game")
        } footer: {
            Text("Koe quotes these when you drift.")
        }
        Section {
            if let boss = game.boss {
                LabeledContent(
                    boss.title,
                    value: String(localized: "\(GameRules.daysLeft(boss, today: store.today, calendar: store.calendar)) days left")
                )
                ForEach(store.state.active) { commitment in
                    Button {
                        store.toggleQuest(commitment.id)
                    } label: {
                        Label(commitment.title, systemImage: GameRules.serves(commitment, boss) ? "checkmark.circle.fill" : "circle")
                    }
                    .foregroundStyle(.primary)
                    .accessibilityHint(Text("Marks it as a quest for the boss fight"))
                }
            }
            TextField(game.boss == nil ? "This month's project" : "Start a new boss fight", text: $newBoss)
            if !newBoss.trimmingCharacters(in: .whitespaces).isEmpty {
                DatePicker("Ends", selection: $newBossEnd, in: Date.now..., displayedComponents: .date)
                Button("Start boss fight") {
                    store.startBossFight(newBoss, endsOn: DayKey(newBossEnd, calendar: store.calendar))
                    newBoss = ""
                }
            }
        } header: {
            Text("Boss fight")
        } footer: {
            Text("Tap a commitment to make it a quest. Koe flags days where nothing moves the fight.")
        }
        .onAppear {
            newBossEnd = GameRules.defaultEnd(from: store.today, calendar: store.calendar).date(calendar: store.calendar)
        }
    }

    private func field(_ title: LocalizedStringKey, _ path: WritableKeyPath<Game, String>) -> some View {
        TextField(
            title,
            text: Binding(get: { game[keyPath: path] }, set: { value in store.updateGame { $0[keyPath: path] = value } }),
            axis: .vertical
        )
    }
}

/// Constraints: what you won't trade for the goal. Koe can ask each evening whether they held.
struct KoeRulesSection: View {
    let store: LifeStore
    @State private var draft = ""
    @State private var askEvening = true

    var body: some View {
        Section {
            ForEach(store.state.koe.game.rules) { rule in
                VStack(alignment: .leading) {
                    Text(rule.text)
                    if let time = rule.checkAt {
                        Text("Koe asks at \(time.description)").font(.meta).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in
                store.updateGame { $0.rules.remove(atOffsets: offsets) }
            }
            TextField("Add a rule, like \"No work after 10 PM\"", text: $draft)
                .onSubmit(add)
            Toggle("Ask me each evening", isOn: $askEvening)
        } header: {
            Text("Rules")
        }
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.updateGame { $0.rules.append(Rule(text: text, checkAt: askEvening ? TimeOfDay(hour: 21) : nil)) }
        draft = ""
    }
}

/// What Koe remembers: about you, about its own work, and the method it runs on (read-only).
struct KoeMemorySection: View {
    let store: LifeStore
    @State private var editing: MemoryEntry?
    @State private var editText = ""
    @State private var newMemory = ""

    var body: some View {
        Section {
            ForEach(store.state.koe.recall(limit: 60)) { entry in
                Button {
                    editing = entry
                    editText = entry.text
                } label: {
                    VStack(alignment: .leading) {
                        Text(entry.text).foregroundStyle(.primary)
                        Text(caption(entry)).font(.meta).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in
                let entries = store.state.koe.recall(limit: 60)
                for index in offsets {
                    store.forgetMemory(entries[index].id)
                }
            }
            TextField("Tell Koe something to remember", text: $newMemory)
                .onSubmit {
                    store.addMemory(newMemory)
                    newMemory = ""
                }
            DisclosureGroup("The method Koe runs on") {
                ForEach(KoeMethod.principles, id: \.self) { Text($0).font(.meta) }
            }
        } header: {
            Text("Memory")
        } footer: {
            Text("Memory stays on this iPhone. Swipe to forget; tap to correct. Koe never overwrites a correction.")
        }
        .alert("Correct this", isPresented: Binding(get: { editing != nil }, set: {
            if !$0 {
                editing = nil
            }
        })) {
            TextField("Memory", text: $editText)
            Button("Save") {
                if let editing {
                    store.correctMemory(editing.id, text: editText)
                }
                editing = nil
            }
            Button("Cancel", role: .cancel) { editing = nil }
        }
    }

    private func caption(_ entry: MemoryEntry) -> String {
        let who = entry.scope == .user ? String(localized: "About you") : String(localized: "Koe learned")
        let source = switch entry.source {
        case .seed: String(localized: "from your reset")
        case .feedback: String(localized: "you told Koe")
        case .outcome: String(localized: "from what happened")
        case .discovery: String(localized: "from what you said")
        }
        return "\(who) · \(source)"
    }
}

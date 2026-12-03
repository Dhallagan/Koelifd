import Core
import DesignSystem
import LifeKit
import SwiftUI

/// Everything Koe is following up on, plus practices to adopt.
struct CommitmentsSheet: View {
    let store: LifeStore
    @Environment(\.dismiss) private var dismiss

    private var items: [Agenda.Item] { Agenda.items(for: store.today, in: store.state, calendar: store.calendar) }
    private var later: [Commitment] {
        let today = Set(items.map(\.id))
        return store.state.active.filter { !today.contains($0.id) }
    }

    private var unadopted: [CommitmentParser.Draft] {
        let titles = Set(store.state.active.map { $0.title.lowercased() })
        return Practices.suggested.filter { !titles.contains($0.title.lowercased()) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Today") {
                    if items.isEmpty {
                        Text("Nothing due today.").foregroundStyle(.secondary)
                    }
                    ForEach(items) { item in
                        CommitmentRow(commitment: item.commitment, streak: Agenda.streak(item.commitment, today: store.today, calendar: store.calendar), answer: item.answeredToday)
                            .swipeActions { dropButton(item.commitment) }
                    }
                }
                if !later.isEmpty {
                    Section("Later") {
                        ForEach(later) { commitment in
                            CommitmentRow(commitment: commitment, streak: 0, answer: nil)
                                .swipeActions { dropButton(commitment) }
                        }
                    }
                }
                if !unadopted.isEmpty {
                    Section {
                        ForEach(unadopted, id: \.title) { draft in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(draft.title)
                                    Text("\(draft.schedule.label) · \(draft.checkInTime.description)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Add") { store.adopt(draft) }
                                    .buttonStyle(.bordered)
                                    .accessibilityLabel("Add \(draft.title)")
                            }
                        }
                    } header: {
                        Text("Practices")
                    } footer: {
                        Text("Small daily moves that compound. Add one, Koe will check in.")
                    }
                }
            }
            .navigationTitle("Commitments")
            .tint(Theme.Colors.signal)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func dropButton(_ commitment: Commitment) -> some View {
        Button("Drop", role: .destructive) { store.drop(commitment.id) }
    }
}

struct CommitmentRow: View {
    let commitment: Commitment
    let streak: Int
    let answer: Outcome?

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: status.symbol).foregroundStyle(status.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(commitment.title)
                Text("\(commitment.schedule.label) · \(commitment.checkInTime.description)")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text(statusWord).font(.footnote.weight(.semibold)).foregroundStyle(status.color)
        }
        .accessibilityElement(children: .combine)
    }

    private var status: StatusKind {
        switch answer {
        case .done?: .kept
        case .notToday?: .moved
        case .dropped?: .dropped
        case nil: .open
        }
    }

    /// Departures-board status word at the trailing edge.
    private var statusWord: String {
        switch answer {
        case .done?: streak > 1 ? String(localized: "Kept · \(streak)d") : String(localized: "Kept")
        case .notToday?: String(localized: "Moved")
        case .dropped?: String(localized: "Dropped")
        case nil: String(localized: "Due \(commitment.checkInTime.description)")
        }
    }
}

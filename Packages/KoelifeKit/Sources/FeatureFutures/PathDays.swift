import Core
import DesignSystem
import LifeKit
import SwiftUI

/// A Monday-to-Sunday week you can page through. Each day shows how it went: a pie for what was
/// kept, red for a slip, an empty ring for days still ahead.
struct WeekStrip: View {
    let store: LifeStore
    let drift: Drift?
    let selected: DayKey
    let select: (DayKey) -> Void

    private var monday: DayKey {
        var mondayFirst = store.calendar
        mondayFirst.firstWeekday = 2
        let date = selected.date(calendar: store.calendar)
        return DayKey(mondayFirst.dateInterval(of: .weekOfYear, for: date)?.start ?? date, calendar: store.calendar)
    }

    var body: some View {
        let days = (0 ..< 7).map { monday.adding(days: $0, calendar: store.calendar) }
        VStack(spacing: 0) {
            HStack {
                Text(selected.date(calendar: store.calendar).formatted(.dateTime.month(.wide)).uppercased())
                    .font(.caption.weight(.semibold)).tracking(0.8).foregroundStyle(.secondary)
                Spacer()
                Button("Previous week", systemImage: "chevron.left") { select(selected.adding(days: -7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .accessibilityIdentifier("path.week.previous")
                Button("Next week", systemImage: "chevron.right") { select(selected.adding(days: 7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .accessibilityIdentifier("path.week.next")
            }
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayButton(day)
                }
            }
        }
    }

    private func dayButton(_ day: DayKey) -> some View {
        let date = day.date(calendar: store.calendar)
        let isSelected = day == selected
        let isToday = day == store.today
        let slip = drift?.days.first { $0.day == day }?.isSlip ?? false
        let share = day <= store.today ? TwoFutures.on(day, in: store.state, calendar: store.calendar).kept : nil
        return Button { select(day) } label: {
            VStack(spacing: Theme.Spacing.xs) {
                Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption2)
                Text(date.formatted(.dateTime.day())).font(.body.weight(isToday ? .bold : .semibold).monospacedDigit())
                    .lineLimit(1)
                Group {
                    if slip {
                        Circle().fill(Theme.Colors.deadline)
                    } else if let share {
                        ProgressPie(share, color: isSelected ? Theme.Colors.onSelection : Theme.Colors.accent, size: 8)
                    } else {
                        Circle().strokeBorder(isSelected ? Theme.Colors.onSelection : Theme.Colors.checkboxStroke, lineWidth: 1.5)
                    }
                }
                .frame(width: 8, height: 8)
            }
            .foregroundStyle(isSelected ? Theme.Colors.onSelection : isToday ? Theme.Colors.accent : .secondary)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(isSelected ? Theme.Colors.selection : .clear, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue(slip ? String(localized: "Slipped") : share.map { "\(Int(($0 * 100).rounded())) percent kept" } ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("path.day.\(day.description)")
        // Seven columns can't hold two-digit numbers past the first accessibility size: the strip stops
        // growing there (like the system calendars) and a long press shows the day large.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityShowsLargeContentViewer()
    }
}

/// The selected day's to-dos as plain rows: checkbox, title, one gray line under it. Today you can
/// check them off (long-press to move one to tomorrow or drop it); past days show what happened, with
/// misses in red; days ahead show what's due.
struct DayTodos: View {
    let store: LifeStore
    let day: DayKey

    var body: some View {
        let todos = rows
        VStack(alignment: .leading, spacing: 0) {
            if todos.isEmpty {
                Hairline()
                Text(day < store.today ? LocalizedStringKey("Nothing was due.") : LocalizedStringKey("Nothing due."))
                    .font(.subheadline).foregroundStyle(.secondary)
                    .padding(.vertical, Theme.Spacing.m)
            }
            ForEach(todos) { row in
                Hairline()
                PathTodoRow(row: row, store: store, day: day)
            }
        }
    }

    private var rows: [PathTodo] {
        let calendar = store.calendar
        let boss = store.state.koe.game.boss
        if day >= store.today {
            return Agenda.items(for: day, in: store.state, calendar: calendar).map { item in
                let commitment = item.commitment
                var notes: [PathTodo.Note] = [.plain(commitment.checkInTime.description)]
                if item.isOverdue {
                    notes.append(.plain(String(localized: "Overdue")))
                }
                if GameRules.serves(commitment, boss) {
                    notes.append(.urgent(String(localized: "Boss")))
                }
                switch item.answeredToday {
                case .done?:
                    let streak = Agenda.streak(commitment, today: day, calendar: calendar)
                    if streak > 1 {
                        notes.append(.plain(String(localized: "\(streak) in a row")))
                    }
                case .notToday?: notes.append(.plain(String(localized: "Moved to tomorrow")))
                default: break
                }
                let state: CheckState = item.answeredToday == .done ? .done : item.answeredToday == .dropped ? .cancelled : .open
                let isToday = day == store.today
                return PathTodo(
                    id: commitment.id, title: commitment.rowTitle, state: state, notes: notes,
                    // Moved to tomorrow can still be done today; done and dropped are final here.
                    canCheck: isToday && (item.answeredToday == nil || item.answeredToday == .notToday),
                    canAnswer: isToday && item.answeredToday == nil
                )
            }
        }
        let answered: [PathTodo] = store.state.commitments.compactMap { commitment in
            guard let outcome = commitment.checkIn(on: day)?.outcome else { return nil }
            let note: PathTodo.Note = switch outcome {
            case .done: .plain(String(localized: "Done"))
            case .notToday: .plain(String(localized: "Moved"))
            case .dropped: .plain(String(localized: "Dropped"))
            }
            return PathTodo(
                id: commitment.id, title: commitment.rowTitle, state: outcome == .done ? .done : outcome == .dropped ? .cancelled : .open,
                notes: [note], canCheck: false, canAnswer: false
            )
        }
        // Rebuilt for that day, so finishing something later doesn't erase the day it was missed.
        let missed = Drift.missed(on: day, in: store.state, calendar: calendar).map { commitment in
            PathTodo(
                id: commitment.id, title: commitment.rowTitle, state: .open,
                notes: [.plain(commitment.checkInTime.description), .urgent(String(localized: "Missed"))], canCheck: false, canAnswer: false
            )
        }
        return answered + missed
    }
}

struct PathTodo: Identifiable {
    enum Note {
        case plain(String)
        case urgent(String)
    }

    let id: UUID
    let title: String
    let state: CheckState
    let notes: [Note]
    /// Today, and not yet done or dropped.
    let canCheck: Bool
    /// Today, and not answered yet: move or drop.
    let canAnswer: Bool
}

struct PathTodoRow: View {
    let row: PathTodo
    let store: LifeStore
    let day: DayKey
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            Button { store.answer(.done, commitmentID: row.id, day: day) } label: {
                // 44pt is the minimum hit area (HIG and the UI test accessibility audit).
                Checkbox(row.state).frame(width: 36, height: 40, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!row.canCheck)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.body.weight(.medium))
                    // One line, as in the design; at accessibility sizes it may wrap rather than cut off.
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .foregroundStyle(row.state == .open ? .primary : .secondary)
                    .strikethrough(row.state != .open, color: .secondary)
                notes.font(.footnote)
            }
            .padding(.vertical, Theme.Spacing.s)
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .contextMenu {
            if row.canAnswer {
                Button("Move to tomorrow", systemImage: "calendar") {
                    store.answer(.notToday, commitmentID: row.id, day: day)
                }
                Button("Drop", systemImage: "xmark.square", role: .destructive) {
                    store.answer(.dropped, commitmentID: row.id, day: day)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(row.state == .done ? "Done" : row.state == .cancelled ? "Dropped" : "Open")
        .accessibilityAction(named: "Mark done") {
            if row.canCheck {
                store.answer(.done, commitmentID: row.id, day: day)
            }
        }
        .accessibilityAction(named: "Move to tomorrow") {
            if row.canAnswer {
                store.answer(.notToday, commitmentID: row.id, day: day)
            }
        }
        .accessibilityIdentifier("path.todo")
    }

    /// "9:00 AM · Overdue · 13 in a row", urgent parts in red.
    private var notes: Text {
        row.notes.enumerated().reduce(Text(verbatim: "")) { text, entry in
            let separator = entry.offset == 0 ? Text(verbatim: "") : Text(verbatim: " · ").foregroundStyle(.secondary)
            let part = switch entry.element {
            case let .plain(value): Text(value).foregroundStyle(.secondary)
            case let .urgent(value): Text(value).foregroundStyle(Theme.Colors.deadline)
            }
            return text + separator + part
        }
    }
}

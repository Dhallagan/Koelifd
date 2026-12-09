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
        VStack(spacing: Theme.Spacing.s) {
            HStack {
                Text(selected.date(calendar: store.calendar).formatted(.dateTime.month(.wide)))
                    .font(.heading).foregroundStyle(.secondary)
                Spacer()
                Button("Previous week", systemImage: "chevron.left") { select(selected.adding(days: -7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("path.week.previous")
                Button("Next week", systemImage: "chevron.right") { select(selected.adding(days: 7, calendar: store.calendar)) }
                    .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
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
                Group {
                    if slip {
                        Circle().fill(Theme.Colors.deadline)
                    } else if let share {
                        ProgressPie(share, color: isSelected ? Theme.Colors.onAccent : Theme.Colors.accent, size: 8)
                    } else {
                        Circle().strokeBorder(isSelected ? Theme.Colors.onAccent : Theme.Colors.checkboxStroke, lineWidth: 1.5)
                    }
                }
                .frame(width: 8, height: 8)
            }
            .foregroundStyle(isSelected ? Theme.Colors.onAccent : isToday ? Theme.Colors.accent : .secondary)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(isSelected ? Theme.Colors.accent : .clear, in: .rect(cornerRadius: 14))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue(slip ? String(localized: "Slipped") : share.map { "\(Int(($0 * 100).rounded())) percent kept" } ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("path.day.\(day.description)")
    }
}

/// The selected day's to-dos. Today you can check them off; past days show what happened; days
/// ahead show what's coming.
struct DayTodos: View {
    let store: LifeStore
    let day: DayKey

    var body: some View {
        if day == store.today {
            TodayVotes(store: store, futures: TwoFutures.on(day, in: store.state, calendar: store.calendar))
        } else if day < store.today {
            pastDay
        } else {
            futureDay
        }
    }

    @ViewBuilder private var pastDay: some View {
        let answered = store.state.commitments.compactMap { commitment in
            commitment.checkIn(on: day).map { (commitment, $0.outcome) }
        }
        // Rebuilt for that day, so finishing something later doesn't erase the day it was missed.
        let missed = Drift.missed(on: day, in: store.state, calendar: store.calendar)
        ListHeading(heading)
        if answered.isEmpty, missed.isEmpty {
            Text("Nothing was due.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(answered, id: \.0.id) { entry in
            let outcome = entry.1
            TodoRow(entry.0.title, state: outcome == .done ? .done : .cancelled) {
                if outcome == .notToday {
                    Tag(String(localized: "Moved"), symbol: "calendar", color: Theme.Colors.someday)
                } else if outcome == .dropped {
                    Tag(String(localized: "Dropped"), symbol: "xmark", color: Theme.Colors.someday)
                }
            }
        }
        ForEach(missed) { commitment in
            TodoRow(commitment.title, state: .open) {
                Tag(String(localized: "Missed"), symbol: "flag.fill", color: Theme.Colors.deadline)
            }
        }
    }

    @ViewBuilder private var futureDay: some View {
        let items = Agenda.items(for: day, in: store.state, calendar: store.calendar)
        ListHeading(heading)
        if items.isEmpty {
            Text("Nothing due yet.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(items) { item in
            TodoRow(item.commitment.title, state: .open) {
                Tag(item.commitment.checkInTime.description, symbol: "bell")
            }
        }
    }

    private var heading: LocalizedStringKey {
        "\(day.date(calendar: store.calendar).formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))"
    }
}

/// Today's commitments as to-dos: tap the box to keep it, or move it to tomorrow.
struct TodayVotes: View {
    let store: LifeStore
    let futures: TwoFutures

    var body: some View {
        let items = Agenda.items(for: store.today, in: store.state, calendar: store.calendar)
        ListHeading("Today") {
            // Same population as the votes: finished one-offs leave the agenda but still count today.
            Text("\(futures.forVision) of \(futures.forVision + futures.forAntiVision + futures.open)")
                .font(.meta).foregroundStyle(.secondary)
        }
        if items.isEmpty {
            Text("Nothing due today. Tap + to add what you'll do.").font(.notes).foregroundStyle(.secondary).padding(.top, Theme.Spacing.s)
        }
        ForEach(items) { item in
            let state: CheckState = item.answeredToday == .done ? .done : item.answeredToday == .dropped ? .cancelled : .open
            HStack(alignment: .top) {
                TodoRow(
                    item.commitment.title,
                    state: state,
                    toggle: state == .open ? { store.answer(.done, commitmentID: item.id, day: store.today) } : nil
                ) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Tag(item.commitment.checkInTime.description, symbol: "bell")
                        if item.isOverdue {
                            Tag(String(localized: "Overdue"), symbol: "flag.fill", color: Theme.Colors.deadline)
                        }
                        if item.answeredToday == .notToday {
                            Tag(
                                String(localized: "Tomorrow"),
                                symbol: "calendar",
                                color: Theme.Colors.someday
                            )
                        }
                    }
                }
                if state == .open, item.answeredToday == nil {
                    Button("Tomorrow", systemImage: "calendar") { store.answer(.notToday, commitmentID: item.id, day: store.today) }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(Theme.Colors.someday)
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityLabel("Move \(item.commitment.title) to tomorrow")
                }
            }
        }
    }
}

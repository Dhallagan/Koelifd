import Core
import Foundation
import Testing

@Suite("Capture parser")
struct ParserTests {
    let parser = CommitmentParser(calendar: utc)
    let wednesday = day(2026, 12, 2)

    @Test("The example from the pitch: two commitments, due date and daily time")
    func pitchExample() {
        let drafts = parser.parse("Apply to the Stripe job by Friday, write every morning at 7", today: wednesday)
        #expect(drafts.count == 2)
        #expect(drafts[0].title == "Apply to the Stripe job")
        #expect(drafts[0].schedule == .once(due: day(2026, 12, 4)))
        #expect(drafts[1].title == "Write")
        #expect(drafts[1].schedule == .daily)
        #expect(drafts[1].checkInTime == TimeOfDay(hour: 7))
    }

    @Test("Separate sentences are separate commitments; times and decimals stay whole")
    func sentences() {
        let drafts = parser.parse("Call mom tomorrow. Submit the application by Friday.", today: wednesday)
        #expect(drafts.map(\.title) == ["Call mom", "Submit the application"])
        #expect(drafts.last?.schedule == .once(due: day(2026, 12, 4)))
        #expect(parser.parse("Run 3.5 miles tomorrow at 7 p.m. sharp", today: wednesday).count == 1)
        let late = parser.parse("Call mom tomorrow at 7 p.m. Submit the application by Friday.", today: wednesday)
        #expect(late.map(\.title) == ["Call mom", "Submit the application"])
    }

    @Test("'By Friday' on a Friday is today; 'next Friday' is a week out", arguments: [
        ("Submit the application by Friday", day(2026, 12, 4)),
        ("Submit the application this Friday", day(2026, 12, 4)),
        ("Submit the application next Friday", day(2026, 12, 11)),
    ])
    func sameDayWeekday(text: String, due: DayKey) {
        let drafts = parser.parse(text, today: day(2026, 12, 4))
        #expect(drafts.first?.schedule == .once(due: due))
    }

    @Test("'Every weekday' is a weekday recurrence, like the placeholder suggests")
    func everyWeekday() {
        let drafts = parser.parse("Write every weekday at 7am", today: wednesday)
        #expect(drafts.first?.schedule == .weekdays)
        #expect(drafts.first?.title == "Write")
    }

    @Test("A typed 'p.m.' at the end still means the evening")
    func trailingDottedMeridiem() {
        let drafts = parser.parse("Call mom tomorrow at 9 p.m.", today: wednesday)
        #expect(drafts == [.init(title: "Call mom", schedule: .once(due: day(2026, 12, 3)), checkInTime: TimeOfDay(hour: 21))])
    }

    @Test("A comma after the time keeps the time")
    func commaAfterTime() {
        let call = parser.parse("Call mom tomorrow at 9pm, after dinner", today: wednesday)
        #expect(call.map(\.checkInTime) == [TimeOfDay(hour: 21)])
        #expect(call.map(\.title) == ["Call mom, after dinner"])
        let write = parser.parse("Write every morning at 7am, before breakfast", today: wednesday)
        #expect(write.map(\.checkInTime) == [TimeOfDay(hour: 7)])
    }

    @Test("Morning and evening words decide a bare hour")
    func bareHourContext() {
        #expect(parser.parse("Run every morning at 6", today: wednesday).map(\.checkInTime) == [TimeOfDay(hour: 6)])
        #expect(parser.parse("Call mom at 8 tonight", today: wednesday).map(\.checkInTime) == [TimeOfDay(hour: 20)])
        #expect(parser.parse("Call mom at 5", today: wednesday).map(\.checkInTime) == [TimeOfDay(hour: 17)])
        #expect(parser.parse("Read every night at 12", today: wednesday).map(\.checkInTime) == [TimeOfDay(hour: 0)])
        #expect(parser.parse("Call mom at 12", today: wednesday).map(\.checkInTime) == [TimeOfDay(hour: 12)])
    }

    @Test("Every weekday named in a weekly habit is kept")
    func weeklyDayList() {
        let drafts = parser.parse("Run every Monday and Wednesday at 7am", today: wednesday)
        #expect(drafts == [.init(title: "Run", schedule: .weekly([2, 4]), checkInTime: TimeOfDay(hour: 7))])
        let three = parser.parse("Lift each Tuesday, Thursday and Saturday", today: wednesday)
        #expect(three.map(\.schedule) == [.weekly([3, 5, 7])])
        let short = parser.parse("Lift each Tue, Thu and Sat at 7am", today: wednesday)
        #expect(short == [.init(title: "Lift", schedule: .weekly([3, 5, 7]), checkInTime: TimeOfDay(hour: 7))])
        #expect(parser.parse("Run every Mon and Wed", today: wednesday).map(\.schedule) == [.weekly([2, 4])])
    }

    @Test("A comma after a schedule or deadline keeps it")
    func commaAfterSchedule() {
        #expect(parser.parse("Run every Monday, before breakfast", today: wednesday).map(\.schedule) == [.weekly([2])])
        let submit = parser.parse("Submit the application by Friday, after work", today: wednesday)
        #expect(submit.map(\.schedule) == [.once(due: day(2026, 12, 4))])
    }

    @Test("Monthly habits stay monthly", arguments: [
        ("Move $500 to savings every month", 2),
        ("Pay rent on the 1st of every month", 1),
        ("Review the budget monthly on the 15th", 15),
        ("Call grandma each month on the 3rd", 3),
    ])
    func monthly(text: String, dayOfMonth: Int) {
        let drafts = parser.parse(text, today: wednesday)
        #expect(drafts.map(\.schedule) == [.monthly(day: dayOfMonth)])
        #expect(drafts.first.map { !$0.title.lowercased().contains("month") } == true)
    }

    @Test("'In a month' is not a monthly habit")
    func inAMonth() {
        #expect(parser.parse("Finish the book in a month", today: wednesday).first?.schedule != .monthly(day: 2))
    }

    @Test("Filler like 'I need to' is stripped")
    func filler() {
        let drafts = parser.parse("I need to call mom tomorrow", today: wednesday)
        #expect(drafts == [.init(title: "Call mom", schedule: .once(due: day(2026, 12, 3)), checkInTime: .evening)])
    }

    @Test("'and' only splits when a new action follows")
    func andSplitting() {
        #expect(parser.parse("buy salt and pepper", today: wednesday).count == 1)
        #expect(parser.parse("email Sam and book flights", today: wednesday).map(\.title) == ["Email Sam", "Book flights"])
    }

    @Test(arguments: [
        ("read 10 pages daily", Schedule.daily),
        ("deep work weekdays at 1pm", Schedule.weekdays),
        ("call dad every sunday", Schedule.weekly([1])),
        ("pay rent today", Schedule.once(due: DayKey(year: 2026, month: 12, day: 2))),
        ("ship the essay next week", Schedule.once(due: DayKey(year: 2026, month: 12, day: 7))),
        ("renew passport in 10 days", Schedule.once(due: DayKey(year: 2026, month: 12, day: 12))),
        ("finish the deck", Schedule.once(due: nil)),
    ])
    func schedules(text: String, expected: Schedule) {
        #expect(parser.parse(text, today: wednesday).first?.schedule == expected)
    }

    @Test(arguments: [
        ("gym at 6", TimeOfDay(hour: 18)),
        ("gym at 6am", TimeOfDay(hour: 6)),
        ("submit report by 5:30pm", TimeOfDay(hour: 17, minute: 30)),
        ("meditate every morning", TimeOfDay(hour: 9)),
        ("journal tonight", TimeOfDay(hour: 20)),
        ("stretch", TimeOfDay.evening),
    ])
    func times(text: String, expected: TimeOfDay) {
        #expect(parser.parse(text, today: wednesday).first?.checkInTime == expected)
    }

    @Test("Empty and whitespace give nothing")
    func empty() {
        #expect(parser.parse("   \n ; ", today: wednesday).isEmpty)
    }
}

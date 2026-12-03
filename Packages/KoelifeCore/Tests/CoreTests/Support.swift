import Core
import Foundation

let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    return calendar
}()

/// 2026-12-02 is a Wednesday.
func at(_ y: Int, _ m: Int, _ d: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d, hour: hour, minute: minute))!
}

func day(_ y: Int, _ m: Int, _ d: Int) -> DayKey { DayKey(year: y, month: m, day: d) }

func started(_ commitments: [Commitment] = []) -> LifeState {
    var state = LifeState(commitments: commitments)
    state.settings.onboardingDone = true
    return state
}

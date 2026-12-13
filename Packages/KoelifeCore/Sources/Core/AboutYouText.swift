import Foundation

/// Turning an assistant's long answers into what Koe shows and checks on: one short line per
/// direction field, and "time — action" moves as commitments.
public extension AboutYouImport {
    /// One short line from a long answer: the first sentence, without an
    /// "On an ordinary Tuesday five years from now," lead-in, cut at a comma or "and" so it
    /// stays under about `maxWords` words. Short text comes back unchanged.
    static func brief(_ text: String, maxWords: Int = 12) -> String {
        var line = firstSentence(text).trimmed
        guard !line.isEmpty else { return "" }
        let setting = normalized(line)
        let leadIns = ["on an ordinary tuesday", "in five years", "five years from now"]
        // Any "In ten years," / "In 5 years," / "A year from now," lead-in goes too.
        let years = #"^(in (a|one|two|three|five|ten|twenty|\d+) years?|(a|one|two|three|five|ten|\d+) years? from now)\b"#
        let yearsLeadIn = setting.range(of: years, options: .regularExpression) != nil
        if leadIns.contains(where: { setting.hasPrefix($0) }) || yearsLeadIn, let comma = line.firstIndex(of: ",") {
            line = String(line[line.index(after: comma)...]).trimmed
        }
        line = cut(fixFirstPerson(line), maxWords: maxWords)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;:\u{2014}\u{2013}-"))
        guard let first = line.first else { return "" }
        line = first.uppercased() + line.dropFirst()
        if let last = line.last, !".!?…".contains(last) {
            line += "."
        }
        return line
    }

    /// The first `maxWords` words, ending at the last comma or " and " inside them when there is one.
    private static func cut(_ line: String, maxWords: Int) -> String {
        let words = line.split(separator: " ")
        guard words.count > maxWords else { return line }
        let head = words.prefix(maxWords).joined(separator: " ")
        let breaks = [head.range(of: ",", options: .backwards), head.range(of: " and ", options: .backwards)]
            .compactMap(\.self)
            .filter { head.distance(from: head.startIndex, to: $0.lowerBound) > 20 }
        // No clause break to end on: say so with "…" rather than a full stop mid-phrase ("the same weekly.").
        guard let last = breaks.max(by: { $0.lowerBound < $1.lowerBound }) else {
            let little: Set = ["a", "an", "the", "of", "to", "for", "and", "or", "with", "in", "on", "at", "that", "which", "who", "my"]
            var kept = head.split(separator: " ").map(String.init)
            while kept.count > 1, let end = kept.last, little.contains(end.lowercased()) {
                kept.removeLast()
            }
            return kept.joined(separator: " ") + "…"
        }
        return String(head[..<last.lowerBound])
    }

    /// "what I starts" → "what I start": assistants turning "you" into "I" leave the verb behind.
    /// Only common verbs, so words like "focus" are never touched.
    internal static func fixFirstPerson(_ line: String) -> String {
        let verbs = [
            ("starts", "start"), ("finishes", "finish"), ("builds", "build"), ("ships", "ship"), ("says", "say"),
            ("wants", "want"), ("needs", "need"), ("makes", "make"), ("does", "do"), ("cares", "care"),
            ("creates", "create"), ("commits", "commit"), ("promises", "promise"), ("plans", "plan"), ("keeps", "keep"),
        ]
        var result = line
        for (wrong, right) in verbs {
            result = result.replacingOccurrences(of: " I \(wrong) ", with: " I \(right) ")
                .replacingOccurrences(of: " I \(wrong),", with: " I \(right),")
                .replacingOccurrences(of: " I \(wrong).", with: " I \(right).")
        }
        if let last = verbs.first(where: { result.hasSuffix(" I \($0.0)") }) {
            result = String(result.dropLast(last.0.count)) + last.1
        }
        return result
    }

    /// "12:30 pm — Choose one outcome" → ("Choose one outcome", "12:30 pm"): the fixed template's
    /// "time — action" form. Nil when the move doesn't start with a time.
    static func leadingTime(_ move: String) -> (action: String, time: String)? {
        let pattern = #"^\s*(\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.))\s*[\u2014\u2013:\-]+\s*(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: move, range: NSRange(move.startIndex..., in: move)),
              let time = Range(match.range(at: 1), in: move),
              let rest = Range(match.range(at: 2), in: move)
        else { return nil }
        return (String(move[rest]).trimmed, String(move[time]))
    }

    /// A "time — action" move as one commitment at that time, due within the next 24 hours: today, or
    /// tomorrow when today's time has passed. Nil for any other kind of move.
    static func timedMoveDraft(_ move: String, at now: Date, calendar: Calendar) -> CommitmentParser.Draft? {
        // Only the leading time sets the check-in; times or dates inside the action stay as text.
        guard let timed = leadingTime(move), let time = clockTime(timed.time) else { return nil }
        let today = DayKey(now, calendar: calendar)
        let late = time.on(today, calendar: calendar) <= now
        return CommitmentParser.Draft(
            title: timed.action,
            schedule: .once(due: late ? today.adding(days: 1, calendar: calendar) : today),
            checkInTime: time
        )
    }

    /// "12:30 pm", "7 am", "9:15 p.m." → a time of day.
    internal static func clockTime(_ text: String) -> TimeOfDay? {
        let lower = text.lowercased().replacingOccurrences(of: ".", with: "")
        let isPM = lower.contains("pm")
        let digits = lower.replacingOccurrences(of: "am", with: "").replacingOccurrences(of: "pm", with: "").trimmed
        let parts = digits.split(separator: ":").map { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard let hour = parts.first ?? nil, (1 ... 12).contains(hour) else { return nil }
        let minute = parts.count > 1 ? (parts[1] ?? 0) : 0
        guard (0 ..< 60).contains(minute) else { return nil }
        return TimeOfDay(hour: hour % 12 + (isPM ? 12 : 0), minute: minute)
    }

    /// "12:30 pm — Choose one outcome" → "Choose one outcome at 12:30 pm", so the parser reads the
    /// time as the check-in time instead of keeping it in the title.
    static func timeLast(_ move: String) -> String {
        guard let found = leadingTime(move) else { return move }
        return "\(found.action) at \(found.time)"
    }
}

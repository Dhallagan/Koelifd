import Foundation

/// Turns quick capture text into commitments without any AI:
/// "apply for the Stripe job by Friday and write every day at 7am"
/// → [Apply for the Stripe job (due Fri, 6 PM), Write (daily, 7 AM)].
/// The language model does better on messy input; this is the always-available fallback.
public struct CommitmentParser: Sendable {
    public struct Draft: Sendable, Equatable {
        public var title: String
        public var schedule: Schedule
        public var checkInTime: TimeOfDay

        public init(title: String, schedule: Schedule, checkInTime: TimeOfDay) {
            self.title = title
            self.schedule = schedule
            self.checkInTime = checkInTime
        }
    }

    public var calendar: Calendar

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    public func parse(_ text: String, today: DayKey) -> [Draft] {
        split(text).compactMap { parseOne($0, today: today) }
    }

    func split(_ text: String) -> [String] {
        var parts: [String] = []
        for line in text.components(separatedBy: CharacterSet(charactersIn: "\n;•")) {
            for sentence in Self.sentences(in: line) {
                parts += splitClauses(sentence)
            }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
            .filter { !$0.isEmpty }
    }

    /// "Call mom tomorrow. Submit the application by Friday." is two actions. Splits after a sentence
    /// end, keeping "9 p.m." and "3.5 miles" whole.
    static func sentences(in line: String) -> [String] {
        // "7 p.m. Submit…" ends a sentence: keep that full stop, drop the abbreviation's own dots.
        var text = line.replacingOccurrences(
            of: #"\b([aApP])\.[mM]\.(?=\s+[A-Z]|\s*$)"#, with: "$1m.", options: .regularExpression
        )
        text = text.replacingOccurrences(of: #"\b([aApP])\.[mM]\.?"#, with: "$1m", options: .regularExpression)
        let decimalPoint = "\u{2024}"
        text = text.replacingOccurrences(of: #"(\d)\.(\d)"#, with: "$1" + decimalPoint + "$2", options: .regularExpression)
        return text.replacingOccurrences(of: #"([.?!])\s+"#, with: "$1\n", options: .regularExpression)
            .components(separatedBy: "\n")
            .map { $0.replacingOccurrences(of: decimalPoint, with: ".") }
    }

    /// Splits on commas and "and" only when the next clause starts like a new action,
    /// so "salt and pepper" or "Sam, Alex and me" stay together.
    private func splitClauses(_ line: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: #"\s*,\s*(?:and\s+)?|\s+and\s+(?:also\s+|then\s+)?"#, options: [.caseInsensitive]
        ) else { return [line] }
        let nsLine = line as NSString
        var pieces: [String] = []
        var last = 0
        for match in regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length)) {
            pieces.append(nsLine.substring(with: NSRange(location: last, length: match.range.location - last)))
            pieces.append(nsLine.substring(with: match.range))
            last = match.range.location + match.range.length
        }
        pieces.append(nsLine.substring(from: last))
        var result: [String] = [pieces[0]]
        var index = 1
        while index + 1 < pieces.count {
            let separator = pieces[index]
            let next = pieces[index + 1]
            if Self.startsWithAction(next) {
                result.append(next)
            } else if let previous = result.popLast() {
                result.append(previous + separator + next)
            }
            index += 2
        }
        return result
    }

    static func startsWithAction(_ clause: String) -> Bool {
        var words = clause.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        let lead: Set = [
            "i", "i'll", "i’ll", "need", "to", "have", "has", "gotta", "should", "will", "also", "then", "must", "want",
            "remind", "me", "i'm", "i’m", "going", "gonna",
        ]
        while let first = words.first, lead.contains(first) {
            words.removeFirst()
        }
        guard let first = words.first else { return false }
        return verbs.contains(first)
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    func parseOne(_ raw: String, today: DayKey) -> Draft? {
        var text = " " + raw.lowercased() + " "
        var original = " " + raw + " "
        var schedule: Schedule = .once(due: nil)
        var time: TimeOfDay?

        // Finds `pattern` in the lowercased text, removes it from both copies, returns its groups.
        func remove(_ pattern: String) -> [String]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
            else { return nil }
            var groups: [String] = []
            for index in 0 ..< match.numberOfRanges {
                if let range = Range(match.range(at: index), in: text) {
                    groups.append(String(text[range]))
                } else {
                    groups.append("")
                }
            }
            if let range = Range(match.range, in: text) {
                text.replaceSubrange(range, with: " ")
            }
            if let first = regex.firstMatch(in: original, range: NSRange(original.startIndex..., in: original)),
               let range = Range(first.range, in: original)
            {
                original.replaceSubrange(range, with: " ")
            }
            return groups
        }

        // Time: "at 7", "at 7am", "at 7:30 pm", "by 5pm"
        if let groups = remove(#"\s(?:at|by|@)\s?(\d{1,2})(?::(\d{2}))?\s?(am|pm|a\.m\.?|p\.m\.?)?(?=[\s,.;:!?])"#) {
            var hour = Int(groups[1]) ?? 9
            let minute = Int(groups[2]) ?? 0
            let meridiem = groups[3].replacingOccurrences(of: ".", with: "")
            if meridiem == "pm", hour < 12 {
                hour += 12
            }
            if meridiem == "am", hour == 12 {
                hour = 0
            }
            if meridiem.isEmpty, hour == 12, ["night", "tonight"].contains(where: { raw.lowercased().contains($0) }) {
                hour = 0 // "every night at 12" is midnight, not noon
            } else if meridiem.isEmpty, hour < 12 {
                // A bare hour: "every morning at 6" is 6 AM, "at 8 tonight" is 8 PM,
                // and otherwise "at 5" usually means 5 PM.
                let lower = raw.lowercased()
                let evening = ["evening", "night", "tonight", "afternoon"].contains { lower.contains($0) }
                if evening || (hour < 7 && !lower.contains("morning")) {
                    hour += 12
                }
            }
            time = TimeOfDay(hour: hour, minute: minute)
        }

        // Recurrence, then a one-off due date.
        if let groups =
            remove(#"\s(?:every ?day|daily|each day|every single day|(?:every|each) (morning|afternoon|evening|night))(?=[\s,.;:!?])"#)
        {
            schedule = .daily
            if time == nil {
                switch groups[1] {
                case "morning": time = TimeOfDay(hour: 9)
                case "afternoon": time = TimeOfDay(hour: 15)
                case "evening", "night": time = TimeOfDay(hour: 20)
                default: break
                }
            }
        } else if remove(#"\s(?:(?:on |every )?weekdays|every weekday)(?=[\s,.;:!?])"#) != nil {
            schedule = .weekdays
        } else if let groups = remove(
            #"\s(?:every|each) ((?:"# + Self.dayNames + #")s?(?:(?:\s*,\s*(?:and\s+)?|\s+and\s+)(?:"# + Self.dayNames + #")s?)*)(?=[\s,.;:!?])"#
        ) {
            // "every Monday and Wednesday", "each Tue, Thu" keep every day named.
            let list = groups[1]
            let names = try? NSRegularExpression(pattern: #"\b"# + Self.dayNames, options: .caseInsensitive)
            let days = names?.matches(in: list, range: NSRange(list.startIndex..., in: list)).compactMap { match in
                Range(match.range, in: list).map { Self.weekday(String(list[$0])) }
            } ?? []
            schedule = .weekly(Set(days))
        } else if let groups = remove(
            #"\s(?:(?:on )?the (\d{1,2})(?:st|nd|rd|th)? of )?(?:every|each) month(?: on the (\d{1,2})(?:st|nd|rd|th)?)?(?=[\s,.;:!?])"#
        ) ?? remove(#"\smonthly(?: on the (\d{1,2})(?:st|nd|rd|th)?)?(?=[\s,.;:!?])"#).map({ ["", "", $0[1]] }) {
            // "every month", "monthly on the 15th", "on the 1st of each month". No day named: today's.
            let named = Int(groups[1]) ?? Int(groups[2])
            let day = named ?? calendar.component(.day, from: today.date(calendar: calendar))
            schedule = .monthly(day: min(max(day, 1), 31))
        } else if let due = dueDate(remove: remove, today: today) {
            schedule = .once(due: due)
        }

        // Loose time-of-day words.
        if time == nil {
            if remove(#"\s(?:in the |this )?morning(?=[\s,.;:!?])"#) != nil {
                time = TimeOfDay(hour: 9)
            } else if remove(#"\s(?:in the |this )?afternoon(?=[\s,.;:!?])"#) != nil {
                time = TimeOfDay(hour: 15)
            } else if remove(#"\s(?:in the evening|this evening)(?=[\s,.;:!?])"#) != nil || raw.lowercased().contains("tonight") {
                time = TimeOfDay(hour: 20)
            }
        }

        let title = cleanTitle(original)
        guard !title.isEmpty else { return nil }
        return Draft(title: title, schedule: schedule, checkInTime: time ?? .evening)
    }

    private func dueDate(remove: (String) -> [String]?, today: DayKey) -> DayKey? {
        if remove(#"\s(?:by |before )?(?:today|tonight|this evening|eod|end of day)(?=[\s,.;:!?])"#) != nil {
            return today
        }
        if remove(#"\s(?:by |before |on )?tomorrow(?=[\s,.;:!?])"#) != nil {
            return today.adding(days: 1, calendar: calendar)
        }
        if remove(#"\s(?:by |before )?(?:end of (?:the )?week|this weekend)(?=[\s,.;:!?])"#) != nil {
            return next(weekday: 6, from: today, allowToday: true) // Friday
        }
        if remove(#"\s(?:by |before )?next week(?=[\s,.;:!?])"#) != nil {
            return next(weekday: 2, from: today.adding(days: 1, calendar: calendar), allowToday: true)
        }
        let weekdays = "sunday|monday|tuesday|wednesday|thursday|friday|saturday|mon|tue|tues|wed|thu|thur|thurs|fri"
        // "by/on/this Friday" said on a Friday means today; "next Friday" or a bare "Friday" means the next one.
        if let groups = remove(#"\s(by |before |on |this |next )?("# + weekdays + #")(?=[\s,.;:!?])"#) {
            let qualifier = groups[1].trimmingCharacters(in: .whitespaces).lowercased()
            let allowToday = ["by", "on", "this"].contains(qualifier)
            return next(weekday: Self.weekday(groups[2]), from: today, allowToday: allowToday)
        }
        if let groups = remove(#"\sin (\d{1,2}) days?(?=[\s,.;:!?])"#), let count = Int(groups[1]) {
            return today.adding(days: count, calendar: calendar)
        }
        return nil
    }

    /// Full names first, so "tuesday" never stops at "tue".
    private static let dayNames =
        "(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday|sun|mon|tues|tue|wed|thurs|thur|thu|fri|sat)"

    private func next(weekday: Int, from day: DayKey, allowToday: Bool) -> DayKey {
        var cursor = allowToday ? day : day.adding(days: 1, calendar: calendar)
        for _ in 0 ..< 7 {
            if calendar.component(.weekday, from: cursor.date(calendar: calendar)) == weekday {
                return cursor
            }
            cursor = cursor.adding(days: 1, calendar: calendar)
        }
        return cursor
    }

    private func cleanTitle(_ text: String) -> String {
        var words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let fillers: Set = [
            "i",
            "need",
            "to",
            "have",
            "gotta",
            "should",
            "must",
            "want",
            "will",
            "i'll",
            "i’ll",
            "remember",
            "remind",
            "me",
            "i'm",
            "i’m",
            "going",
            "gonna",
        ]
        // Strip leading filler like "I need to", "remind me to", "I should".
        while let first = words.first, fillers.contains(first.lowercased()) {
            words.removeFirst()
        }
        // Strip dangling connectors at the end.
        while let last = words.last, ["by", "on", "at", "and", "the", "every", "before"].contains(last.lowercased()) {
            words.removeLast()
        }
        var title = words.joined(separator: " ")
            // A removed time can leave its comma behind: "Call mom , after dinner".
            .replacingOccurrences(of: #"\s+([,.;:!?])"#, with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        if let first = title.first {
            title = first.uppercased() + title.dropFirst()
        }
        return title
    }

    static func weekday(_ name: String) -> Int {
        switch name.lowercased().prefix(3) {
        case "sun": 1
        case "mon": 2
        case "tue": 3
        case "wed": 4
        case "thu": 5
        case "fri": 6
        default: 7
        }
    }

    static let verbs: Set<String> = [
        "apply", "write", "call", "email", "text", "send", "book", "pay", "finish", "start", "read", "go", "run",
        "walk", "train", "lift", "meditate", "journal", "ship", "publish", "post", "record", "submit", "buy",
        "clean", "cook", "learn", "practice", "study", "plan", "review", "follow", "reach", "ask", "tell",
        "schedule", "cancel", "fix", "update", "prepare", "prep", "file", "sign", "renew", "message", "meet",
        "do", "make", "get", "take", "work", "build", "draft", "edit", "pitch", "research", "visit", "see",
    ]
}

/// Dan Koe-inspired daily practices the user can adopt with one tap.
public enum Practices {
    public static let suggested: [CommitmentParser.Draft] = [
        .init(title: "Write for 30 minutes", schedule: .daily, checkInTime: TimeOfDay(hour: 10)),
        .init(title: "Do a 2-hour deep work block on my main project", schedule: .weekdays, checkInTime: TimeOfDay(hour: 13)),
        .init(title: "Read 10 pages", schedule: .daily, checkInTime: TimeOfDay(hour: 21)),
        .init(title: "Train or walk for 30 minutes", schedule: .daily, checkInTime: TimeOfDay(hour: 18)),
        .init(title: "Reflect: what did I avoid today?", schedule: .daily, checkInTime: TimeOfDay(hour: 21, minute: 30)),
    ]
}

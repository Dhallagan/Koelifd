import Foundation

/// What the person's own AI assistant (ChatGPT, Claude…) knows about them, pasted in from the
/// "Copy this into ChatGPT or Claude" import (spec 0004). Koelife never talks to those assistants:
/// the person copies our prompt there and pastes the reply back. It stays on the iPhone and is only
/// given to the on-device agents.
public struct AboutYou: Codable, Sendable, Equatable {
    /// The reply as pasted, trimmed and capped at `AboutYouImport.maxLength`.
    public var text: String
    public var importedAt: Date

    public init(text: String, importedAt: Date) {
        self.text = text
        self.importedAt = importedAt
    }

    /// The reply split under the prompt's headings, in the prompt's order.
    public var sections: [AboutYouImport.Section] {
        AboutYouImport.sections(in: text)
    }

    /// Text of one heading, empty when the reply left it out.
    public func section(_ heading: AboutYouImport.Heading) -> String {
        sections.first { $0.heading == heading }?.text ?? ""
    }

    /// "Next 24 hours" actions, one per line, as commitment text ("Write 500 words by 9pm").
    public var moves: [String] {
        AboutYouImport.moves(in: section(.moves))
    }

    /// Koe's direction from the import. Replies to the older prompt, without the last three
    /// headings, fall back to the closest parts. Empty fields mean the reply didn't say.
    public var direction: Direction {
        let goals = section(.goals).split(whereSeparator: \.isNewline)
            .map { AboutYouImport.stripMarkers(String($0)) }
            .filter { !$0.isEmpty }
        let becoming = AboutYouImport.oneLine(section(.becoming))
        let drifting = section(.drifting)
        let year = AboutYouImport.oneLine(section(.yearGoal))
        let month = AboutYouImport.oneLine(section(.monthProject))
        return Direction(
            // Only an explicit answer: a paragraph about what you want isn't an identity statement.
            // Each is condensed to one short line: these show as headlines, not paragraphs.
            identity: AboutYouImport.brief(AboutYouImport.identityStatement(becoming)),
            vision: AboutYouImport.brief(section(.wanting)),
            antiVision: AboutYouImport.brief(drifting.isEmpty ? section(.tolerating) : drifting),
            yearGoal: AboutYouImport.brief(year.isEmpty ? (goals.first ?? "") : year),
            currentFocus: AboutYouImport.brief(month.isEmpty ? (goals.dropFirst().first ?? "") : month)
        )
    }
}

public enum AboutYouImport {
    /// Longer replies are cut: the on-device model reads only a short excerpt anyway.
    public static let maxLength = 8000
    /// Shorter than this isn't a profile ("Sure! Here's…" or an empty paste).
    public static let minLength = 80

    /// The headings the prompt asks for. The ideas follow the reset (what you tolerate, what your
    /// behavior says you want, the life you drift into, the life you want); the wording is our own.
    public enum Heading: String, CaseIterable, Sendable, Codable {
        case now = "Who you are now"
        case tolerating = "What you keep tolerating"
        case behavior = "What your behavior says you want"
        case drifting = "The life you're drifting into"
        case wanting = "The life you want"
        case goals = "Goals and projects"
        case becoming = "Who you're becoming"
        case yearGoal = "One goal for this year"
        case monthProject = "This month's project"
        case inTheWay = "What gets in your way"
        case constraints = "What you won't sacrifice"
        case moves = "Three moves for the next 24 hours"

        /// Short label for the import's summary list.
        public var label: String {
            switch self {
            case .now: "Who you are"
            case .tolerating: "What you tolerate"
            case .behavior: "What you really want"
            case .drifting: "The life you're drifting into"
            case .wanting: "The life you want"
            case .goals: "Goals and projects"
            case .becoming: "Who you're becoming"
            case .yearGoal: "Your goal this year"
            case .monthProject: "This month"
            case .inTheWay: "What gets in your way"
            case .constraints: "What you won't sacrifice"
            case .moves: "Three moves for today"
            }
        }
    }

    public struct Section: Sendable, Equatable {
        public let heading: Heading
        public let text: String

        public init(heading: Heading, text: String) {
            self.heading = heading
            self.text = text
        }
    }

    /// The text the person copies into ChatGPT or Claude. It asks for what the assistant already
    /// knows (memory and past chats), honestly, under fixed headings Koelife can read back.
    /// Marks the end of the reply's block. Anything after it (a follow-up question, advice) is dropped.
    public static let endMarker = "END KOELIFE"

    /// A fixed template, so ChatGPT and Claude answer the same way every time, even when the prompt is
    /// pasted into a chat that already has messages. One labeled line per part, moves as "time — action",
    /// all in one code block so the assistant's own Copy button copies just the block.
    public static let prompt: String = {
        let fields = [
            (Heading.now, "work, home, the people around me, what my days actually look like"),
            (Heading.tolerating, "the dull dissatisfaction I've learned to live with, the complaints I repeat but never act on"),
            (Heading.behavior, "judging by what I do, not what I say, and what I might be protecting myself from"),
            (Heading.drifting, "where I end up in five years if nothing changes, in one line of 12 words or fewer"),
            (Heading.wanting, "the life I want, in one line of 12 words or fewer"),
            (Heading.goals, "what I'm working on now and what I've said I want this year"),
            (Heading.becoming, "who I'm becoming, starting \"I am\", 12 words or fewer"),
            (
                Heading.yearGoal,
                "the single goal for the next 12 months that would change the most, 12 words or fewer; pick one, don't list options"
            ),
            (Heading.monthProject, "the one project for this month that moves that goal, 12 words or fewer"),
            (Heading.inTheWay, "the patterns, fears and habits that keep stopping me"),
            (Heading.constraints, "what I care about too much to give up for any goal"),
        ]
        let lines = fields.map { "\($0.0.rawValue.uppercased()): <\($0.1)>" }.joined(separator: "\n")
        let moves = (1 ... 3).map { _ in "- <time in the next 24 hours, like 7:30 am> — <one concrete action toward the year goal>" }
            .joined(separator: "\n")
        let fence = String(repeating: "`", count: 3)
        return """
        I'm setting up Koelife, an app that helps me change my life and follows up on what I say I'll do. \
        Using everything you know about me from our past conversations and your memory, fill in the template below. \
        Be specific and be brutal: I'd rather hear the truth than be flattered. Talk to me as "you".

        Rules:
        - Reply with only the template, filled in, inside one code block. Nothing before it, nothing after it.
        - Don't ask me questions, offer options or give advice outside the template.
        - Even if this chat already has earlier messages, start fresh and use this exact format.
        - Keep every label exactly as written. Each answer goes on the same line as its label.
        - Be short. Where a line asks for 12 words or fewer, stick to it; the rest get one or two sentences.
        - Use only what you actually know. If you don't know something, write "Not sure".
        - Exactly three moves, each a time then a dash then a short action.

        \(fence)
        \(lines)
        \(Heading.moves.rawValue.uppercased()):
        \(moves)
        \(endMarker)
        \(fence)
        """
    }()

    /// Cleans a pasted reply. Nil when it's too short to be a profile.
    /// Code fences and anything after the end marker are removed.
    public static func clean(_ pasted: String) -> String? {
        var lines: [Substring] = []
        for line in pasted.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false) {
            let bare = line.trimmingCharacters(in: .whitespaces)
            if normalized(stripMarkers(bare)) == normalized(endMarker) {
                break
            }
            if bare.hasPrefix(String(repeating: "`", count: 3)) {
                continue
            }
            lines.append(line)
        }
        let text = lines.joined(separator: "\n").trimmed
        guard text.count >= minLength else { return nil }
        guard text.count > maxLength else { return text }
        let cut = text.prefix(maxLength)
        if let lineBreak = cut.lastIndex(of: "\n") {
            return String(cut[..<lineBreak]).trimmed
        }
        return String(cut)
    }

    /// Splits a reply under the known headings. Assistants vary the markup ("## X", "**X**", "X:",
    /// "1. X"), and may say "I" or "you", so headings are matched loosely. Text before the first heading is
    /// ignored; unknown headings stay with the section above them.
    public static func sections(in text: String) -> [Section] {
        var found: [Heading: [String]] = [:]
        var current: Heading?
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if let heading = matchHeading(in: line) {
                current = heading
                if found[heading] == nil {
                    found[heading] = []
                }
                // "What gets in your way: fear of judgment" keeps the text after the colon.
                if let colon = line.firstIndex(of: ":") {
                    let rest = stripMarkers(String(line[line.index(after: colon)...]))
                    if !rest.isEmpty {
                        found[heading]?.append(rest)
                    }
                }
                continue
            }
            if let current {
                found[current]?.append(line)
            }
        }
        return Heading.allCases.compactMap { heading in
            guard let lines = found[heading] else { return nil }
            let body = lines.joined(separator: "\n").trimmed
            guard !body.isEmpty, normalized(body) != "not sure" else { return nil }
            return Section(heading: heading, text: body)
        }
    }

    /// The first line of a part, list markers removed and quotes around it dropped.
    public static func oneLine(_ text: String) -> String {
        let first = text.split(whereSeparator: \.isNewline).map { stripMarkers(String($0)) }.first { !$0.isEmpty } ?? ""
        return first.trimmingCharacters(in: CharacterSet(charactersIn: "\"\u{201C}\u{201D}"))
    }

    /// "You are someone who ships" → "I am someone who ships"; empty stays empty.
    public static func identityStatement(_ line: String) -> String {
        var text = line.trimmed
        guard !text.isEmpty else { return "" }
        for (from, replacement) in [("You are ", "I am "), ("You're ", "I'm "), ("You\u{2019}re ", "I'm ")] where text.hasPrefix(from) {
            text = replacement + text.dropFirst(from.count)
        }
        return text
    }

    /// One short line from a long answer: the first sentence, without an
    /// "On an ordinary Tuesday five years from now," lead-in, cut at a comma or "and" so it
    /// stays under about `maxWords` words. Short text comes back unchanged.
    public static func brief(_ text: String, maxWords: Int = 12) -> String {
        var line = firstSentence(text).trimmed
        guard !line.isEmpty else { return "" }
        let setting = normalized(line)
        let leadIns = ["on an ordinary tuesday", "in five years", "five years from now"]
        if leadIns.contains(where: { setting.hasPrefix($0) }), let comma = line.firstIndex(of: ",") {
            line = String(line[line.index(after: comma)...]).trimmed
        }
        line = cut(fixFirstPerson(line), maxWords: maxWords)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;:\u{2014}\u{2013}-"))
        guard let first = line.first else { return "" }
        line = first.uppercased() + line.dropFirst()
        if let last = line.last, !".!?".contains(last) {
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
        guard let last = breaks.max(by: { $0.lowerBound < $1.lowerBound }) else { return head }
        return String(head[..<last.lowerBound])
    }

    /// "what I starts" → "what I start": assistants turning "you" into "I" leave the verb behind.
    /// Only common verbs, so words like "focus" are never touched.
    static func fixFirstPerson(_ line: String) -> String {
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

    /// The first sentence of a longer answer, for Koe's messages.
    public static func firstSentence(_ text: String) -> String {
        let line = oneLine(text)
        guard let end = line.firstIndex(where: { ".!?".contains($0) }) else { return line }
        return String(line[...end])
    }

    /// "12:30 pm — Choose one outcome" → ("Choose one outcome", "12:30 pm"): the fixed template's
    /// "time — action" form. Nil when the move doesn't start with a time.
    public static func leadingTime(_ move: String) -> (action: String, time: String)? {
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
    public static func timedMoveDraft(_ move: String, at now: Date, calendar: Calendar) -> CommitmentParser.Draft? {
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
    static func clockTime(_ text: String) -> TimeOfDay? {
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
    public static func timeLast(_ move: String) -> String {
        guard let found = leadingTime(move) else { return move }
        return "\(found.action) at \(found.time)"
    }

    /// Up to three moves from the moves section, with list markers removed.
    public static func moves(in text: String) -> [String] {
        let lines = text.split(whereSeparator: \.isNewline)
            .map { stripMarkers(String($0)) }
            .filter { !$0.isEmpty && normalized($0) != "not sure" }
        return Array(lines.prefix(3))
    }

    /// Context for an on-device agent: the parts that help plan, within `limit` characters.
    public static func agentContext(_ about: AboutYou?, limit: Int = 1200) -> String {
        guard let about else { return "" }
        let wanted: [Heading] = [.now, .behavior, .wanting, .becoming, .goals, .yearGoal, .monthProject, .inTheWay, .constraints]
        var result = ""
        for section in about.sections where wanted.contains(section.heading) {
            let entry = section.heading.label.uppercased() + ": " + section.text.replacingOccurrences(of: "\n", with: " ")
            let remaining = limit - result.count - (result.isEmpty ? 0 : 1)
            guard remaining > 40 else { break }
            result += (result.isEmpty ? "" : "\n") + String(entry.prefix(remaining))
        }
        return result
    }

    // MARK: Matching

    static func matchHeading(in line: String) -> Heading? {
        let trimmedLine = line.trimmed
        guard !trimmedLine.isEmpty else { return nil }
        let isMarked = trimmedLine.hasPrefix("#") || trimmedLine.hasPrefix("**") || trimmedLine.hasPrefix("__")
        var candidate = stripMarkers(trimmedLine)
        var hadColon = false
        if let colon = candidate.firstIndex(of: ":") {
            // "__The life you want__: …" leaves closing markers before the colon.
            candidate = stripMarkers(String(candidate[..<colon]))
            hadColon = true
        }
        // Only the heading part is limited: "What gets in your way: <a long answer>" still counts.
        guard candidate.count < 80 else { return nil }
        // A plain line only counts as a heading when it is exactly the heading, or the heading and a colon.
        let key = normalized(candidate)
        for heading in Heading.allCases where key == normalized(heading.rawValue) || key == firstPerson(heading) {
            if isMarked || hadColon || key == normalized(trimmedLine) || key == normalized(stripMarkers(trimmedLine)) {
                return heading
            }
        }
        return nil
    }

    /// The same heading as the person would write it ("Who I am now").
    private static func firstPerson(_ heading: Heading) -> String {
        normalized(heading.rawValue)
            .replacingOccurrences(of: "you're", with: "i'm")
            .replacingOccurrences(of: "who you are", with: "who i am")
            .replacingOccurrences(of: "you keep", with: "i keep")
            .replacingOccurrences(of: "you won't", with: "i won't")
            .replacingOccurrences(of: "you want", with: "i want")
            .replacingOccurrences(of: "your", with: "my")
    }

    static func stripMarkers(_ line: String) -> String {
        let leading = CharacterSet(charactersIn: "#*_-•>·– \t")
        func dropLeading(_ text: inout String) {
            while let first = text.unicodeScalars.first, leading.contains(first) {
                text.removeFirst()
            }
        }
        var text = line.trimmed
        dropLeading(&text)
        // "1. ", "2) ", then any markers after it ("2. **Put your phone away**").
        if let dot = text.firstIndex(where: { $0 == "." || $0 == ")" }),
           text[..<dot].allSatisfy(\.isNumber), !text[..<dot].isEmpty
        {
            text = String(text[text.index(after: dot)...])
            dropLeading(&text)
        }
        while let last = text.unicodeScalars.last, CharacterSet(charactersIn: "*_ \t").contains(last) {
            text.removeLast()
        }
        return text.trimmed
    }

    static func normalized(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: " .:\t"))
    }
}

public extension ResetFlow {
    /// Saves an import, replacing any earlier one. Returns false (and changes nothing) when the
    /// paste is too short to be a profile. After onboarding, Koe acknowledges it in the thread.
    @discardableResult
    static func importAboutYou(_ pasted: String, into state: inout LifeState, at now: Date) -> Bool {
        guard let text = AboutYouImport.clean(pasted) else { return false }
        let replacing = state.aboutYou != nil
        let about = AboutYou(text: text, importedAt: now)
        state.aboutYou = about
        if state.hasStarted {
            let count = about.sections.count
            var line = replacing ? "Updated what I know about you" : "Got it. I read what your assistant knows about you"
            line += count > 0 ? " (\(count) parts)." : "."
            line += " I'll use it to help plan. It stays on this iPhone."
            state.thread.append(ThreadMessage(at: now, author: .coach, text: line))
        }
        return true
    }

    /// What "Set up Koe with this" would write: the direction and the moves as commitments.
    struct ImportPlan: Sendable, Equatable {
        public var direction: Direction
        public var moves: [CommitmentParser.Draft]

        /// Nothing the import would add.
        public var isEmpty: Bool {
            direction.isEmpty && moves.isEmpty
        }
    }

    /// The plan for an import, without changing anything. A move with no date is due today
    /// (the prompt asks for the next 24 hours); moves already in the list are left out.
    static func importPlan(_ about: AboutYou, for state: LifeState, at now: Date, calendar: Calendar = .current) -> ImportPlan {
        let today = DayKey(now, calendar: calendar)
        let parser = CommitmentParser(calendar: calendar)
        let existing = Set(state.active.map { $0.title.trimmed.lowercased() })
        var drafts: [CommitmentParser.Draft] = []
        // A move can hold more than one action ("Write 500 words by 9pm and send the draft by 10pm"): keep each.
        // A "time — action" move from the fixed template is one action at that time, even with an "and" in it.
        for raw in about.moves {
            for var draft in moveDrafts(raw, parser: parser, at: now, calendar: calendar) {
                // "Next 24 hours": undated means today, or tomorrow when today's time has passed.
                if case .once(nil) = draft.schedule {
                    let late = draft.checkInTime.on(today, calendar: calendar) <= now
                    draft.schedule = .once(due: late ? today.adding(days: 1, calendar: calendar) : today)
                }
                let key = draft.title.trimmed.lowercased()
                guard !existing.contains(key), !drafts.contains(where: { $0.title.trimmed.lowercased() == key }) else { continue }
                drafts.append(draft)
            }
        }
        return ImportPlan(direction: about.direction, moves: drafts)
    }

    private static func moveDrafts(_ raw: String, parser: CommitmentParser, at now: Date, calendar: Calendar) -> [CommitmentParser.Draft] {
        if let timed = AboutYouImport.timedMoveDraft(raw, at: now, calendar: calendar) {
            return [timed]
        }
        let today = DayKey(now, calendar: calendar)
        let move = AboutYouImport.timeLast(raw)
        let parsed = parser.parse(move, today: today)
        return parsed.isEmpty ? [CommitmentParser.Draft(title: move, schedule: .once(due: today), checkInTime: .evening)] : parsed
    }

    /// "Set up Koe with this": writes the import's direction and adds its moves as commitments.
    /// Before onboarding it finishes onboarding and Koe says hello with the plan; after, the
    /// imported fields replace the old ones (blank ones keep what was there) and Koe says what
    /// changed. Returns the commitments added; false-y (empty, nothing changed) without an import.
    @discardableResult
    static func setUpFromImport(_ state: inout LifeState, at now: Date, calendar: Calendar = .current) -> [Commitment] {
        guard let about = state.aboutYou else { return [] }
        let plan = importPlan(about, for: state, at: now, calendar: calendar)
        let created = plan.moves.map {
            Commitment(title: $0.title, schedule: $0.schedule, checkInTime: $0.checkInTime, createdAt: now)
        }
        let wasStarted = state.hasStarted
        state.direction = state.direction.filled(from: plan.direction)
        state.commitments += created
        if wasStarted {
            var line = "Updated your plan from what your AI knows"
            line += created.isEmpty ? "." : ", and added \(created.count) thing\(created.count == 1 ? "" : "s") to check on."
            if !plan.direction.identity.isBlank {
                line += "\nRemember: \(plan.direction.identity.trimmed)"
            }
            state.thread.append(ThreadMessage(at: now, author: .coach, text: line))
            if !created.isEmpty {
                state.thread.append(ThreadMessage(
                    at: now, author: .coach, text: "", kind: .added(commitmentIDs: created.map(\.id), undone: false)
                ))
            }
        } else {
            state.settings.onboardingDone = true
            var lines: [String] = []
            if !plan.direction.identity.isBlank {
                lines.append("Who you're becoming: \u{201C}\(plan.direction.identity.trimmed)\u{201D}")
            } else if !plan.direction.vision.isBlank {
                lines.append("The life we're building: \(AboutYouImport.firstSentence(plan.direction.vision))")
            }
            lines.append(
                created.isEmpty
                    ? "Tell me the first thing you'll do and I'll hold you to it."
                    : "I'll check in on these. Answer with Done, Tomorrow or Drop:"
            )
            for commitment in created {
                lines.append("• \(commitment.title) · \(commitment.schedule.label.lowercasedFirst) at \(commitment.checkInTime)")
            }
            state.thread.append(ThreadMessage(at: now, author: .coach, text: lines.joined(separator: "\n")))
            if !created.isEmpty {
                state.thread.append(ThreadMessage(
                    at: now, author: .coach, text: "", kind: .added(commitmentIDs: created.map(\.id), undone: false)
                ))
            }
            // Today's first message; the morning briefing right under it would be a second hello.
            state.coach.lastBriefing = DayKey(now, calendar: calendar)
        }
        return created
    }

    /// Forgets the import.
    static func removeAboutYou(from state: inout LifeState) {
        state.aboutYou = nil
    }
}

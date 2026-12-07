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
    public static let prompt: String = {
        let headings = [
            (Heading.now, "Work, home, the people around me, what my days actually look like."),
            (Heading.tolerating, "The dull dissatisfaction I've learned to live with, and the complaints I repeat but never act on."),
            (Heading.behavior, "Judging by what I do, not what I say. What might I be protecting myself from?"),
            (Heading.drifting, "If nothing changes for five years, describe an ordinary Tuesday."),
            (Heading.wanting, "What I keep saying I want, and what seems to light me up."),
            (Heading.goals, "What I'm working on now and what I've said I want this year."),
            (Heading.inTheWay, "The patterns, fears and habits that keep stopping me."),
            (Heading.constraints, "What I care about too much to give up for any goal."),
            (Heading.moves, "Exactly three concrete things I can do in the next 24 hours, one per line, each with a when."),
        ]
        let body = headings.map { "## \($0.0.rawValue)\n\($0.1)" }.joined(separator: "\n\n")
        return """
        I'm setting up Koelife, an app that helps me change my life and follows up on what I say I'll do. \
        Based on everything you know about me from our past conversations and your memory, write an honest profile of me. \
        Be specific and be brutal: I'd rather hear the truth than be flattered. \
        Use only what you actually know. If you don't know something, write "Not sure" instead of guessing.

        Talk to me as "you". Plain text, no tables, under 600 words. Use exactly these headings:

        \(body)
        """
    }()

    /// Cleans a pasted reply. Nil when it's too short to be a profile.
    public static func clean(_ pasted: String) -> String? {
        let text = pasted.replacingOccurrences(of: "\r\n", with: "\n").trimmed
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
        let wanted: [Heading] = [.now, .behavior, .wanting, .goals, .inTheWay, .constraints]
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
            candidate = String(candidate[..<colon])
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

    /// Forgets the import.
    static func removeAboutYou(from state: inout LifeState) {
        state.aboutYou = nil
    }
}

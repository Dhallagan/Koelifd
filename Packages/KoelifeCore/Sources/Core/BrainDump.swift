import Foundation

/// Sorts a spoken brain dump into what you'll do and what's just on your mind.
/// Spoken text rambles: it arrives as sentences with filler, and most of it isn't a to-do.
/// A clause becomes a commitment only when it starts like an action or carries a when
/// ("by Friday", "every morning"); everything else is kept as a thought, never dropped.
public enum BrainDump {
    public struct Sorted: Sendable, Equatable {
        public var commitments: [CommitmentParser.Draft]
        public var thoughts: [String]

        public init(commitments: [CommitmentParser.Draft] = [], thoughts: [String] = []) {
            self.commitments = commitments
            self.thoughts = thoughts
        }
    }

    public static func sort(_ text: String, today: DayKey, calendar: Calendar = .current) -> Sorted {
        let parser = CommitmentParser(calendar: calendar)
        var sorted = Sorted()
        for sentence in sentences(in: text) {
            for clause in parser.split(sentence).map(withoutLeadIn).filter({ !$0.isEmpty }) {
                if isCommitment(clause, parser: parser, today: today), let draft = parser.parseOne(clause, today: today) {
                    sorted.commitments.append(draft)
                } else if clause.split(whereSeparator: \.isWhitespace).count >= 3 {
                    sorted.thoughts.append(capitalizedFirst(clause))
                }
            }
        }
        return sorted
    }

    /// Splits on sentence ends and line breaks, and strips spoken filler.
    static func sentences(in text: String) -> [String] {
        var cleaned = " " + text + " "
        // "9 p.m." isn't two sentence ends: keep it as "9 pm" (and keep a real full stop after it).
        cleaned = cleaned.replacingOccurrences(
            of: #"\b([aApP])\.[mM]\.(?=\s+[A-Z]|\s*$)"#, with: "$1m.", options: .regularExpression
        )
        cleaned = cleaned.replacingOccurrences(of: #"\b([aApP])\.[mM]\.?"#, with: "$1m", options: .regularExpression)
        for filler in [#"\b(?:um+|uh+|erm|hmm+)\b[,.]?"#, #"\byou know,?\s"#, #"\b(?:like|basically|honestly),\s"#] {
            cleaned = cleaned.replacingOccurrences(of: filler, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        // "3.5 miles" isn't a sentence end either: hold decimal points aside while splitting.
        let decimalPoint = "\u{2024}"
        cleaned = cleaned.replacingOccurrences(of: #"(\d)\.(\d)"#, with: "$1" + decimalPoint + "$2", options: .regularExpression)
        return cleaned
            .components(separatedBy: CharacterSet(charactersIn: ".?!\n"))
            .map {
                $0.replacingOccurrences(of: decimalPoint, with: ".")
                    .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
    }

    /// "Okay so I need to…" → "I need to…": spoken lead-ins that aren't part of the thought.
    static func withoutLeadIn(_ clause: String) -> String {
        let leadIns: Set = ["okay", "ok", "so", "and", "yeah", "alright", "right", "also", "well", "anyway", "then"]
        var words = clause.split(whereSeparator: \.isWhitespace).map(String.init)
        while let first = words.first, leadIns.contains(first.lowercased().trimmingCharacters(in: .punctuationCharacters)) {
            words.removeFirst()
        }
        return words.joined(separator: " ")
    }

    static func isCommitment(_ clause: String, parser _: CommitmentParser, today _: DayKey) -> Bool {
        if CommitmentParser.startsWithAction(clause) {
            return true
        }
        let intent = #"\b(?:i (?:need|have|want|should|gotta|must|will)|i'll|i’ll|remind me|gotta|have to|need to)\b"#
        let when = #"\b(?:today|tonight|tomorrow|by \w+|every ?\w+|daily|weekdays|this (?:week|weekend|morning|evening)|next week|at \d)"#
        let lower = clause.lowercased()
        return lower.range(of: intent, options: .regularExpression) != nil
            && lower.range(of: when, options: .regularExpression) != nil
    }

    private static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

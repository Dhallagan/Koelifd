import Foundation

/// A goal as a short name: whole words up to about 24 characters, no ellipsis
/// ("Leave the job and go full time" becomes "Leave the job and go"; one long word is cut).
public enum ShortName {
    private static let danglers: Set<String> = [
        "a", "an", "the", "of", "to", "for", "and", "or", "with", "my", "your", "in", "on", "at", "by", "from", "into",
    ]

    public static func make(_ text: String, limit: Int = 24) -> String {
        var line = ResetSession.headline(text, maxLength: 200)
        // Prefer the first clause ("Secure a seed check" from "Secure a seed check by June, so…").
        for breaker in [",", ";", ":", " - ", " \u{2014} ", " by ", " so ", " and ", " while ", " that ", " with ", " to become "] {
            if let range = line.range(of: breaker, options: .caseInsensitive) {
                let clause = String(line[..<range.lowerBound])
                if clause.split(separator: " ").count >= 2 {
                    line = clause
                }
            }
        }
        var name = ""
        for word in line.split(separator: " ") {
            let next = name.isEmpty ? String(word) : name + " " + word
            if next.count > limit {
                break
            }
            name = next
        }
        // Never end on a dangling little word ("Secure a", "Leave the job and").
        var words = name.split(separator: " ").map(String.init)
        while words.count > 1, let last = words.last, danglers.contains(last.lowercased()) {
            words.removeLast()
        }
        let trimmed = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–—"))
        return trimmed.isEmpty ? String(line.prefix(limit)) : trimmed
    }
}

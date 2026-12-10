import Foundation

/// A goal as a short name: at most four whole words and about 24 characters, no ellipsis
/// ("Leave the job and go full time" becomes "Leave the job"; one long word is cut).
public enum ShortName {
    private static let danglers: Set<String> = [
        "a", "an", "the", "of", "to", "for", "and", "or", "with", "my", "your", "in", "on", "at", "by", "from", "into",
        "i", "you", "who", "that", "which", "is", "are", "be", "so", "but", "as",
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
        // At most four words, and never ending on a dangling little word ("Secure a", "Leave the job and").
        var words = Array(name.split(separator: " ").map(String.init).prefix(4))
        while words.count > 1, let last = words.last, danglers.contains(last.lowercased()) {
            words.removeLast()
        }
        let trimmed = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-–—"))
        return trimmed.isEmpty ? String(line.prefix(limit)) : trimmed
    }
}

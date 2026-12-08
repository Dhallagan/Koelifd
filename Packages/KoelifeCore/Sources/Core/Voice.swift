import Foundation

/// Turns the user's first-person words into Koe's second person, for sentences Koe says about them.
///
/// Suggestions and picks are written the way the user would say them ("Work for myself",
/// "Spend one hour on my own thing"). Pasted unchanged into Koe's sentences they read wrong
/// ("You said you want to work for myself"), so they go through `secondPerson` first.
/// Quoted titles stay as written: a quote is the user's own words.
public enum Voice {
    /// "work for myself" → "work for yourself"; "I'm tired by 3pm" → "you're tired by 3pm".
    public static func secondPerson(_ text: String) -> String {
        var result = ""
        var word = ""
        // Whether the last word was "I", so a following "am"/"was" becomes "are"/"were".
        var afterI = false
        // Whether the next word starts a sentence (start of text, or after . ! ?).
        var sentenceStart = true

        func flush() {
            guard !word.isEmpty else { return }
            let (swapped, isI) = swap(word, afterI: afterI)
            result += sentenceStart && swapped != word ? capitalized(swapped) : swapped
            afterI = isI
            sentenceStart = false
            word = ""
        }

        for character in text {
            if character.isLetter || character == "'" || character == "\u{2019}" {
                word.append(character)
            } else {
                flush()
                result.append(character)
                if ".!?".contains(character) {
                    sentenceStart = true
                }
            }
        }
        flush()
        return result
    }

    private static let swaps: [String: String] = [
        "i": "you", "me": "you", "my": "your", "mine": "yours", "myself": "yourself",
        "i'm": "you're", "i've": "you've", "i'll": "you'll", "i'd": "you'd",
    ]

    /// The swapped word, and whether the original was "I".
    private static func swap(_ word: String, afterI: Bool) -> (String, Bool) {
        // Curly apostrophes keep their style.
        let curly = word.contains("\u{2019}")
        let key = word.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        if afterI, key == "am" {
            return ("are", false)
        }
        if afterI, key == "was" {
            return ("were", false)
        }
        guard var swapped = swaps[key] else { return (word, false) }
        if curly {
            swapped = swapped.replacingOccurrences(of: "'", with: "\u{2019}")
        }
        // "My" at a sentence start is handled by the caller; "I" is always uppercase, so only
        // keep capitals for words other than "I" forms.
        if !key.hasPrefix("i"), word.first?.isUppercase == true {
            swapped = capitalized(swapped)
        }
        return (swapped, key == "i")
    }

    private static func capitalized(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

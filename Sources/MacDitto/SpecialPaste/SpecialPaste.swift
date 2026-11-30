import Foundation

/// Implements Ditto's "Special Paste" transformations.
///
/// Every case here maps 1:1 to an entry in Ditto's `IDR_QUICK_PASTE` menu
/// (see the upstream `CP_Main.rc` resource file).
public enum SpecialPaste {

    /// UPPER CASE
    public static func upperCase(_ text: String) -> String {
        text.uppercased()
    }

    /// lower case
    public static func lowerCase(_ text: String) -> String {
        text.lowercased()
    }

    /// Capitalize Case — capitalises the first letter of every word.
    public static func capitalizeCase(_ text: String) -> String {
        text.capitalized
    }

    /// Sentence case — capitalises the first letter of each sentence.
    public static func sentenceCase(_ text: String) -> String {
        // Capitalise after a sentence terminator, and at the very start.
        var result = ""
        var capitalizeNext = true
        for ch in text {
            if capitalizeNext {
                result += String(ch).uppercased()
            } else {
                result += String(ch)
            }
            // A terminator followed by whitespace starts a new sentence.
            if ch == "." || ch == "!" || ch == "?" || ch == "\n" {
                capitalizeNext = true
            } else if !ch.isWhitespace {
                capitalizeNext = false
            }
        }
        return result
    }

    /// Invert Case — swaps upper and lower case characters.
    public static func invertCase(_ text: String) -> String {
        String(text.map { ch in
            if ch.isUppercase { return Character(ch.lowercased()) }
            if ch.isLowercase { return Character(ch.uppercased()) }
            return ch
        })
    }

    /// CamelCase
    public static func camelCase(_ text: String) -> String {
        let words = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        guard let first = words.first else { return text }
        var result = String(first).lowercased()
        for word in words.dropFirst() {
            result += String(word).prefix(1).uppercased() + String(word).dropFirst()
        }
        return result
    }

    /// Trim White Space — removes leading/trailing whitespace and collapses
    /// internal runs of spaces and tabs into a single space.
    public static func trimWhiteSpace(_ text: String) -> String {
        let collapsed = text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return collapsed
    }

    /// Posixify/Paths — converts Windows-style backslash paths to POSIX paths.
    public static func posixifyPaths(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "/")
    }

    /// Ascii Text Only — strips any non-ASCII characters.
    public static func asciiTextOnly(_ text: String) -> String {
        String(text.unicodeScalars.filter { $0.isASCII })
    }

    /// Remove Line Feeds — removes all newlines.
    public static func removeLineFeeds(_ text: String) -> String {
        text.replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
    }

    /// Paste + One Line Feed — appends a single newline.
    public static func addOneLineFeed(_ text: String) -> String {
        text + "\n"
    }

    /// Paste + Two Line Feeds — appends two newlines.
    public static func addTwoLineFeeds(_ text: String) -> String {
        text + "\n\n"
    }

    /// Paste + Current Time — appends the current time.
    public static func addCurrentTime(_ text: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return text + " " + formatter.string(from: Date())
    }

    /// Typoglycemia — keeps the first and last letter of each word and
    /// shuffles the middle characters.
    public static func typoglycemia(_ text: String) -> String {
        text.split(separator: " ", omittingEmptySubsequences: false)
            .map { word -> String in
                let chars = Array(word)
                guard chars.count > 4 else { return String(word) }
                let middle = Array(chars[1..<(chars.count - 1)])
                return String(chars[0]) + String(middle.shuffled()) + String(chars[chars.count - 1])
            }
            .joined(separator: " ")
    }

    /// Slugify — converts text into a URL-friendly slug.
    public static func slugify(_ text: String, separator: String = "-") -> String {
        let lowercased = text.lowercased()
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " "))
        let filtered = lowercased.unicodeScalars
            .filter { allowed.contains($0) }
            .map { Character($0) }
        let words = String(filtered)
            .split(whereSeparator: { $0 == " " || $0 == "-" })
            .map(String.init)
            .filter { !$0.isEmpty }
        return words.joined(separator: separator)
    }

    /// Paste new Guid — replaces the content with a fresh UUID.
    public static func newGuid() -> String {
        UUID().uuidString
    }
}

import Foundation

/// Gives a recognizer without contextual hints (Parakeet) the user's spellings of their words.
/// Apple Speech takes the same words as `contextualStrings` while it listens.
///
/// It only rewrites what clearly is the term: the same letters split across up to three words
/// ("dic tator" → "Dictator", "Type Script" → "TypeScript"), the same word in another case when
/// the term has capitals ("github" → "GitHub"), or a capitalized name one letter away
/// ("Pria" → "Priya", for names of five letters or more).
enum DictationVocabularySnapper {
    static let maximumWindow = 4
    static func apply(_ text: String, terms: [String]) -> String {
        let candidates = terms
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { key(for: $0).count >= 3 }
            .sorted { key(for: $0).count > key(for: $1).count }
        guard !candidates.isEmpty, !text.isEmpty else { return text }

        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { applyToLine(String($0), candidates: candidates) }
            .joined(separator: "\n")
    }

    private static func applyToLine(_ line: String, candidates: [String]) -> String {
        guard !line.isEmpty else { return line }
        var tokens = line.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var index = 0
        while index < tokens.count {
            var replaced = false
            for term in candidates {
                let termKey = key(for: term)
                for width in stride(from: min(maximumWindow, tokens.count - index), through: 1, by: -1) {
                    let window = Array(tokens[index..<(index + width)])
                    guard !window.contains(where: \.isEmpty) else { continue }
                    let core = window.map(strippedCore).joined(separator: " ")
                    guard matches(term: term, termKey: termKey, core: core, width: width) else { continue }
                    let leading = window.first.map(leadingPunctuation) ?? ""
                    let trailing = window.last.map(trailingPunctuation) ?? ""
                    tokens.replaceSubrange(index..<(index + width), with: [leading + term + trailing])
                    replaced = true
                    break
                }
                if replaced { break }
            }
            index += 1
        }
        return tokens.joined(separator: " ")
    }

    private static func matches(term: String, termKey: String, core: String, width: Int) -> Bool {
        guard core != term else { return false }
        let coreKey = key(for: core)
        if coreKey == termKey {
            // A split word is clearly the term; a single word only needs fixing for its capitals.
            return width > 1 || term != term.lowercased()
        }
        // A long term heard with a couple of letters off ("Whisper flow" for "Wispr Flow"). Length,
        // the same first and last letter, and at most two edits keep ordinary words out of reach.
        if termKey.count >= 8, coreKey.count >= 6,
           coreKey.first == termKey.first, coreKey.last == termKey.last,
           editDistance(coreKey, termKey, limit: 2) <= 2 {
            return true
        }
        // A capitalized name with one letter wrong.
        if width == 1, termKey.count >= 5, term.first?.isUppercase == true,
           core.first?.isUppercase == true, !term.contains(" "),
           editDistance(coreKey, termKey, limit: 1) <= 1 {
            return true
        }
        // Phonetic match for vocabulary terms with intentional casing/branding (e.g. "curve" -> "Curvv",
        // "Open Clod" -> "Open Claude", "cooper netties" -> "Kubernetes").
        let isUpperOrMultiWord = width > 1 || core.first?.isUppercase == true
        let minimumCoreLength = isUpperOrMultiWord ? 4 : 5
        guard termKey.count >= 5, coreKey.count >= minimumCoreLength, term != term.lowercased() else { return false }
        let termPhonetic = phoneticKey(for: termKey)
        let corePhonetic = phoneticKey(for: coreKey)
        guard !termPhonetic.isEmpty, termPhonetic == corePhonetic else { return false }
        let maxEdits = isUpperOrMultiWord ? min(3, max(2, termKey.count / 2)) : 1
        return editDistance(coreKey, termKey, limit: maxEdits) <= maxEdits
    }

    /// Phonetic skeleton for English/brand vocabulary matching (`ph->f`, `ck->k`, `c->s/k`, `wh->w`,
    /// silent trailing `e`, collapsed doubles, and dropped interior vowels).
    static func phoneticKey(for key: String) -> String {
        guard !key.isEmpty else { return "" }
        var s = key
        if s.hasPrefix("kn") { s = "n" + s.dropFirst(2) }
        else if s.hasPrefix("wr") { s = "r" + s.dropFirst(2) }
        else if s.hasPrefix("wh") { s = "w" + s.dropFirst(2) }
        s = s.replacingOccurrences(of: "ph", with: "f")
            .replacingOccurrences(of: "ck", with: "k")
            .replacingOccurrences(of: "qu", with: "kw")
            .replacingOccurrences(of: "gh", with: "")
            .replacingOccurrences(of: "x", with: "ks")
            .replacingOccurrences(of: "wh", with: "w")
        let chars = Array(s)
        var mapped: [Character] = []
        mapped.reserveCapacity(chars.count)
        for (index, ch) in chars.enumerated() {
            let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
            let converted: Character
            switch ch {
            case "c":
                converted = (next == "e" || next == "i" || next == "y") ? "s" : "k"
            case "q":
                converted = "k"
            case "z":
                converted = "s"
            default:
                converted = ch
            }
            if mapped.last != converted {
                mapped.append(converted)
            }
        }
        if mapped.count >= 4, mapped.last == "e" {
            mapped.removeLast()
        }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
        var skeleton = ""
        for (index, ch) in mapped.enumerated() where index == 0 || !vowels.contains(ch) {
            skeleton.append(ch)
        }
        return skeleton
    }

    /// Letters and digits only, case- and accent-folded: "Type-Script" and "Type Script" share "typescript".
    static func key(for value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }

    private static func strippedCore(_ token: String) -> String {
        String(token.dropFirst(leadingPunctuation(token).count).dropLast(trailingPunctuation(token).count))
    }

    private static func leadingPunctuation(_ token: String) -> String {
        String(token.prefix { !$0.isLetter && !$0.isNumber })
    }

    private static func trailingPunctuation(_ token: String) -> String {
        let rest = token.drop { !$0.isLetter && !$0.isNumber }
        return String(rest.reversed().prefix { !$0.isLetter && !$0.isNumber }.reversed())
    }

    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a), b = Array(b)
        guard abs(a.count - b.count) <= limit else { return limit + 1 }
        var previous = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...max(b.count, 1) where !b.isEmpty {
                current[j] = min(previous[j] + 1, current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}

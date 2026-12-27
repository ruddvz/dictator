import Foundation

/// Adds Wispr Flow-style structure to dictated prose on this Mac:
/// - Spoken bullet and numbered lists ("bullet point ...", "first ... second ... third ...")
/// - Email greetings and sign-offs ("Hi Sam,\n\n...\n\nBest,\nRudra")
/// - Automatic paragraph breaks on long dictations and topic shifts
///
/// Never runs in Code mode, and stays strictly idempotent when text already has line breaks.
enum DictationStructureFormatter {
    private static let bulletLeadRegex = try! NSRegularExpression(
        pattern: #"(?i)(?:^|(?<=[\s,.;:!?]))(?:next\s+bullet(?:\s+point)?|new\s+bullet(?:\s+point)?|bullet\s+point|bullet)\s+"#)

    private static let explicitNumberItemRegex = try! NSRegularExpression(
        pattern: #"(?i)(?:^|(?<=[\s.;:!?]))(?:number\s+(one|two|three|four|five|six|seven|eight|nine|ten|\d+)|item\s+(one|two|three|four|five|six|seven|eight|nine|ten|\d+)|step\s+(one|two|three|four|five|six|seven|eight|nine|ten|\d+)|(\d+)[.)])\s+"#)

    private static let ordinalItemRegex = try! NSRegularExpression(
        pattern: #"(?i)(?:^|(?<=[.!?]\s)|(?<=:\s))(first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth)(?:\s*,\s*|\s+)"#)

    private static let greetingRegex = try! NSRegularExpression(
        pattern: #"^(?:Hi|Hey|Hello|Dear|Good\s+(?:morning|afternoon|evening))\s+[A-Z][\p{L}'’.-]*(?:\s+[A-Z][\p{L}'’.-]*)?(?:\s+(?:team|all|everyone))?[,!.]?\s+"#,
        options: [])

    private static let signOffPhrases = [
        "best regards", "kind regards", "warm regards", "many thanks", "thanks again",
        "thank you", "talk soon", "see you soon", "all the best", "yours sincerely",
        "sincerely", "respectfully", "warmly", "cheers", "regards", "thanks", "best"
    ]

    private static let signOffRegex = try! NSRegularExpression(
        pattern: #"(?i)(?:^|[.!?]\s+|,\s+)("# + signOffPhrases.joined(separator: "|") + #")(?:\s*,|\s*\.)?(?:\s+([A-Z][\p{L}'’.-]*(?:\s+[A-Z][\p{L}'’.-]*){0,2}))?\.?$"#)

    private static let topicTransitionRegex = try! NSRegularExpression(
        pattern: #"^(?:Also|On another note|Separately|Meanwhile|By the way|In addition|Moving on|Finally|Overall|In summary|To wrap up|One more thing|Regarding|As for|However|That said|Anyway)\b"#)

    private static let sentenceBoundaryRegex = try! NSRegularExpression(
        pattern: #"(?<=[.!?])\s+(?=[A-Z0-9"“(\[])"#)

    private static let numberWordMap: [String: Int] = [
        "one": 1, "first": 1, "1": 1,
        "two": 2, "second": 2, "2": 2,
        "three": 3, "third": 3, "3": 3,
        "four": 4, "fourth": 4, "4": 4,
        "five": 5, "fifth": 5, "5": 5,
        "six": 6, "sixth": 6, "6": 6,
        "seven": 7, "seventh": 7, "7": 7,
        "eight": 8, "eighth": 8, "8": 8,
        "nine": 9, "ninth": 9, "9": 9,
        "ten": 10, "tenth": 10, "10": 10
    ]

    static func format(_ text: String, mode: DictationMode) -> String {
        guard mode != .code, !text.isEmpty else { return text }
        var result = text
        result = formatBulletLists(result)
        result = formatNumberedLists(result)
        if mode == .email || (mode == .natural && looksLikeFullEmail(result)) {
            result = formatEmailStructure(result)
        }
        if mode == .natural || mode == .email {
            result = formatParagraphs(result)
        }
        return result
    }

    // MARK: - Spoken Lists

    static func formatBulletLists(_ text: String) -> String {
        guard !text.contains("\n- ") else { return text }
        let ns = text as NSString
        let matches = bulletLeadRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard matches.count >= 2 else { return text }
        return splitIntoList(text: text, matches: matches) { _ in "- " }
    }

    static func formatNumberedLists(_ text: String) -> String {
        guard !text.contains("\n1. ") else { return text }
        let ns = text as NSString

        let explicitMatches = explicitNumberItemRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        if let sequence = contiguousSequence(from: explicitMatches, in: ns), sequence.count >= 2 {
            return splitIntoList(text: text, matches: sequence) { index in "\(index + 1). " }
        }

        let ordinalMatches = ordinalItemRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        if let sequence = contiguousSequence(from: ordinalMatches, in: ns), sequence.count >= 2 {
            return splitIntoList(text: text, matches: sequence) { index in "\(index + 1). " }
        }

        return text
    }

    private static func contiguousSequence(from matches: [NSTextCheckingResult], in ns: NSString) -> [NSTextCheckingResult]? {
        guard matches.count >= 2 else { return nil }
        var sequence: [NSTextCheckingResult] = []
        var expectedNumber = 1
        for match in matches {
            var token = ""
            for group in 1..<match.numberOfRanges {
                let r = match.range(at: group)
                if r.location != NSNotFound {
                    token = ns.substring(with: r).lowercased()
                    break
                }
            }
            guard let value = numberWordMap[token] else { continue }
            if value == expectedNumber {
                sequence.append(match)
                expectedNumber += 1
            } else if value == 1 && sequence.count < 2 {
                sequence = [match]
                expectedNumber = 2
            }
        }
        return sequence.count >= 2 ? sequence : nil
    }

    private static func splitIntoList(text: String, matches: [NSTextCheckingResult], prefixForIndex: (Int) -> String) -> String {
        let ns = text as NSString
        var lines: [String] = []
        let intro = ns.substring(to: matches[0].range.location).trimmingCharacters(in: .whitespacesAndNewlines)
        if !intro.isEmpty {
            lines.append(intro)
        }
        for (index, match) in matches.enumerated() {
            let start = NSMaxRange(match.range)
            let end = index + 1 < matches.count ? matches[index + 1].range.location : ns.length
            var item = ns.substring(with: NSRange(location: start, length: max(0, end - start)))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            // Drop trailing list separators spoken before the next item ("apples, and", "apples;").
            if index + 1 < matches.count {
                item = item.replacingOccurrences(of: #"(?i)(?:,\s*and|\s+and|[;,])\s*$"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !item.isEmpty else { continue }
            lines.append(prefixForIndex(lines.count - (intro.isEmpty ? 0 : 1)) + capitalizingFirstLetter(item))
        }
        guard lines.count >= 2 else { return text }
        if !intro.isEmpty {
            let listBody = lines.dropFirst().joined(separator: "\n")
            return "\(intro)\n\(listBody)"
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Email Structure

    private static func looksLikeFullEmail(_ text: String) -> Bool {
        let ns = text as NSString
        let hasGreeting = greetingRegex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) != nil
        let hasSignOff = signOffRegex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) != nil
        return hasGreeting && hasSignOff
    }

    static func formatEmailStructure(_ text: String) -> String {
        var result = text
        // 1. Separate greeting from body when followed by at least 2 words.
        if !result.contains("\n") {
            let ns = result as NSString
            if let match = greetingRegex.firstMatch(in: result, range: NSRange(location: 0, length: ns.length)) {
                let rawGreeting = ns.substring(with: match.range).trimmingCharacters(in: .whitespacesAndNewlines)
                let body = ns.substring(from: NSMaxRange(match.range)).trimmingCharacters(in: .whitespacesAndNewlines)
                if body.split(whereSeparator: \.isWhitespace).count >= 3 {
                    let greeting = rawGreeting.hasSuffix(",") || rawGreeting.hasSuffix("!")
                        ? rawGreeting
                        : rawGreeting.replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression) + ","
                    result = "\(greeting)\n\n\(capitalizingFirstLetter(body))"
                }
            }
        }

        // 2. Separate sign-off at the end of a multi-sentence message.
        let paragraphs = result.components(separatedBy: "\n\n")
        if let lastParagraph = paragraphs.last, !lastParagraph.contains("\n") {
            let nsLast = lastParagraph as NSString
            if let match = signOffRegex.firstMatch(in: lastParagraph, range: NSRange(location: 0, length: nsLast.length)),
               match.range.location > 0 {
                let before = nsLast.substring(to: match.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
                let phrase = capitalizingFirstLetter(nsLast.substring(with: match.range(at: 1)).lowercased())
                let name = match.range(at: 2).location != NSNotFound
                    ? nsLast.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
                    : ""
                // Only split a sign-off if there is real body text before it.
                if before.split(whereSeparator: \.isWhitespace).count >= 4 {
                    let bodyEnd = before.last.map { ".!?".contains($0) } == true ? before : before + "."
                    let formattedSignOff = name.isEmpty ? "\(phrase)," : "\(phrase),\n\(name)"
                    var updated = Array(paragraphs.dropLast())
                    updated.append(bodyEnd)
                    updated.append(formattedSignOff)
                    result = updated.joined(separator: "\n\n")
                }
            }
        }
        return result
    }

    // MARK: - Automatic Paragraph Breaks

    static func formatParagraphs(_ text: String) -> String {
        guard !text.contains("\n") else { return text }
        let wordCount = text.split(whereSeparator: \.isWhitespace).count
        let sentences = splitSentences(text)
        guard wordCount >= 55, sentences.count >= 4 else { return text }

        var paragraphs: [[String]] = [[]]
        var currentWords = 0

        for (index, sentence) in sentences.enumerated() {
            let sentenceWords = sentence.split(whereSeparator: \.isWhitespace).count
            let remainingSentences = sentences.count - index
            let isTopicShift = index > 0 && topicTransitionRegex.firstMatch(
                in: sentence, range: NSRange(location: 0, length: (sentence as NSString).length)) != nil

            let shouldBreak = !paragraphs[paragraphs.count - 1].isEmpty
                && remainingSentences >= 2
                && ((isTopicShift && currentWords >= 22)
                    || (paragraphs[paragraphs.count - 1].count >= 3 && currentWords >= 50)
                    || currentWords >= 80)

            if shouldBreak {
                paragraphs.append([sentence])
                currentWords = sentenceWords
            } else {
                paragraphs[paragraphs.count - 1].append(sentence)
                currentWords += sentenceWords
            }
        }

        return paragraphs.map { $0.joined(separator: " ") }.joined(separator: "\n\n")
    }

    private static func splitSentences(_ text: String) -> [String] {
        let ns = text as NSString
        let matches = sentenceBoundaryRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return [text] }
        var sentences: [String] = []
        var start = 0
        for match in matches {
            let sentence = ns.substring(with: NSRange(location: start, length: match.range.location - start))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { sentences.append(sentence) }
            start = NSMaxRange(match.range)
        }
        let tail = ns.substring(from: start).trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { sentences.append(tail) }
        return sentences
    }

    private static func capitalizingFirstLetter(_ text: String) -> String {
        guard let index = text.firstIndex(where: \.isLetter) else { return text }
        return text.replacingCharacters(in: index...index, with: text[index].uppercased())
    }
}

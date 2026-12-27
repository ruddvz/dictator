import AppKit
import Foundation
import Speech

struct DictationLanguage: Identifiable, Hashable {
    static let autoIdentifier = "auto"
    static let autoDetect = DictationLanguage(identifier: autoIdentifier, name: "Auto-detect")

    let identifier: String
    let name: String
    var id: String { identifier }

    static let onDevice: [DictationLanguage] = SFSpeechRecognizer.supportedLocales().compactMap { locale in
        guard SFSpeechRecognizer(locale: locale)?.supportsOnDeviceRecognition == true else { return nil }
        let name = Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
        return DictationLanguage(identifier: locale.identifier, name: name)
    }
    .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

    /// The name in the language itself, for example "Deutsch (Deutschland)".
    var nativeName: String {
        if identifier == Self.autoIdentifier { return "Any language" }
        return Locale(identifier: identifier).localizedString(forIdentifier: identifier) ?? name
    }

    /// The language alone, for example "German".
    var languageName: String {
        if identifier == Self.autoIdentifier { return "Auto-detect" }
        let code = Locale(identifier: identifier).language.languageCode?.identifier ?? identifier
        return Locale.current.localizedString(forLanguageCode: code) ?? name
    }

    /// The region, with the language's own name when it differs, for example "Deutsch · Germany".
    var detail: String {
        if identifier == Self.autoIdentifier { return "WhisperKit detects spoken language" }
        let locale = Locale(identifier: identifier)
        let code = locale.language.languageCode?.identifier ?? identifier
        let native = locale.localizedString(forLanguageCode: code)?.localizedCapitalized
        let region = locale.region.flatMap { Locale.current.localizedString(forRegionCode: $0.identifier) }
        return [native == languageName ? nil : native, region].compactMap { $0 }.joined(separator: " · ")
    }

    /// Matches the query against the local name, the native name and the identifier.
    func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return [name, nativeName, detail, identifier].contains {
            $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    static func named(_ identifier: String) -> DictationLanguage {
        if identifier.caseInsensitiveCompare(autoIdentifier) == .orderedSame { return autoDetect }
        return onDevice.first { $0.identifier == identifier }
            ?? DictationLanguage(identifier: identifier,
                                 name: Locale.current.localizedString(forIdentifier: identifier) ?? identifier)
    }

    static func isSupported(_ identifier: String) -> Bool {
        identifier.caseInsensitiveCompare(autoIdentifier) == .orderedSame
            || onDevice.contains { $0.identifier == identifier }
    }

    static func resolvedAppleLocale(for identifier: String) -> String {
        guard identifier.caseInsensitiveCompare(autoIdentifier) != .orderedSame else {
            if let preferred = Locale.preferredLanguages.first,
               onDevice.contains(where: { $0.identifier == preferred }) {
                return preferred
            }
            return onDevice.contains(where: { $0.identifier == "en-US" }) ? "en-US" : (onDevice.first?.identifier ?? "en-US")
        }
        return identifier
    }
}

enum DictationMode: String, CaseIterable, Identifiable, Codable {
    case automatic = "Automatic"
    case natural = "Natural"
    case message = "Message"
    case email = "Email"
    case code = "Code"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .automatic: "sparkles"
        case .natural: "text.alignleft"
        case .message: "bubble.left"
        case .email: "envelope"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }

    static func resolved(_ requested: DictationMode, bundleIdentifier: String?, windowTitle: String? = nil) -> DictationMode {
        guard requested == .automatic else { return requested }
        let bundle = (bundleIdentifier ?? "").lowercased()
        if bundle == "com.apple.mail" || bundle.contains("outlook") ||
            bundle.contains("superhuman") || bundle.contains("mimestream") ||
            bundle.contains("spark") || bundle.contains("mailmate") { return .email }
        if bundle == "com.apple.mobilesms" || bundle.contains("slack") ||
            bundle.contains("discord") || bundle.contains("teams") ||
            bundle.contains("whatsapp") || bundle.contains("telegram") ||
            bundle.contains("signal") || bundle.contains("mattermost") ||
            bundle.contains("messenger") { return .message }
        if bundle == "com.apple.dt.xcode" || bundle.contains("vscode") ||
            bundle.contains("cursor") || bundle.contains("antigravity") ||
            bundle.contains("jetbrains") || bundle == "com.apple.terminal" ||
            bundle == "com.googlecode.iterm2" || bundle == "com.mitchellh.ghostty" ||
            bundle.contains("warp") || bundle.contains("alacritty") ||
            bundle.contains("kitty") || bundle.contains("wezterm") ||
            bundle.contains("sublime") || bundle.contains("zed") { return .code }
        if let title = windowTitle?.lowercased(), !title.isEmpty, isBrowserBundle(bundle) {
            if title.contains("gmail") || title.contains("outlook") || title.contains("superhuman") ||
                title.contains("fastmail") || title.contains("proton mail") { return .email }
            if title.contains("slack") || title.contains("discord") || title.contains("microsoft teams") ||
                title.contains("whatsapp") || title.contains("telegram") || title.contains("messages") { return .message }
        }
        return .natural
    }

    static func isBrowserBundle(_ bundleIdentifier: String) -> Bool {
        let bundle = bundleIdentifier.lowercased()
        return bundle == "com.apple.safari" || bundle.contains("chrome") ||
            bundle.contains("thebrowser") || bundle.contains("firefox") ||
            bundle.contains("brave") || bundle.contains("edgemac") || bundle.contains("opera")
    }
}

struct DictationAppProfile: Codable, Identifiable, Equatable {
    static let maximumCustomizationBytes = 4_000

    var appName: String
    var bundleIdentifier: String
    var mode: DictationMode
    var vocabulary: String
    var languageIdentifier: String? = nil
    var snippets: String? = nil
    var correctionRules: String? = nil
    var cleansFillers: Bool? = nil
    var writingStylePresetID: UUID? = nil

    var id: String { Self.normalizedBundleIdentifier(bundleIdentifier) }

    static func normalizedBundleIdentifier(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func isValidBundleIdentifier(_ value: String) -> Bool {
        guard value.utf8.count <= 255,
              let expression = try? NSRegularExpression(pattern: #"^[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$"#) else { return false }
        let range = NSRange(value.startIndex..., in: value)
        return expression.firstMatch(in: value, range: range)?.range == range
    }

    static func isValidForBackup(_ profile: DictationAppProfile, writingStyleIDs: Set<UUID>) -> Bool {
        let name = profile.appName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 80, !name.contains(where: \.isNewline),
              isValidBundleIdentifier(profile.bundleIdentifier), profile.mode != .automatic,
              profile.vocabulary.utf8.count <= maximumCustomizationBytes,
              profile.languageIdentifier.map(isValidLanguageIdentifier) ?? true,
              profile.snippets.map({ $0.utf8.count <= maximumCustomizationBytes &&
                  DictationSnippetExpander.validation(for: $0).invalidLines.isEmpty }) ?? true,
              profile.correctionRules.map({ $0.utf8.count <= maximumCustomizationBytes &&
                  DictationCorrectionRules.validation(for: $0).invalidLines.isEmpty }) ?? true,
              profile.writingStylePresetID.map(writingStyleIDs.contains) ?? true else { return false }
        return true
    }

    private static func isValidLanguageIdentifier(_ value: String) -> Bool {
        guard value.utf8.count <= 64,
              let expression = try? NSRegularExpression(pattern: #"^[A-Za-z]{2,8}(?:[-_][A-Za-z0-9]{1,8})*$"#) else { return false }
        let range = NSRange(value.startIndex..., in: value)
        return expression.firstMatch(in: value, range: range)?.range == range
    }

    static func profile(for bundleIdentifier: String?, in profiles: [DictationAppProfile]) -> DictationAppProfile? {
        guard let bundleIdentifier else { return nil }
        let key = normalizedBundleIdentifier(bundleIdentifier)
        guard !key.isEmpty else { return nil }
        return profiles.first { normalizedBundleIdentifier($0.bundleIdentifier) == key }
    }

    static func upserting(_ profile: DictationAppProfile, into profiles: [DictationAppProfile]) -> [DictationAppProfile] {
        let key = normalizedBundleIdentifier(profile.bundleIdentifier)
        guard !key.isEmpty else { return profiles }
        var result = profiles.filter { normalizedBundleIdentifier($0.bundleIdentifier) != key }
        result.append(profile)
        return result.sorted { $0.appName.localizedStandardCompare($1.appName) == .orderedAscending }
    }

    static func resolvedMode(requested: DictationMode, bundleIdentifier: String?, profiles: [DictationAppProfile]) -> DictationMode {
        guard requested == .automatic else { return requested }
        if let profile = profile(for: bundleIdentifier, in: profiles), profile.mode != .automatic {
            return profile.mode
        }
        return DictationMode.resolved(requested, bundleIdentifier: bundleIdentifier)
    }

    static func vocabulary(for bundleIdentifier: String?, in profiles: [DictationAppProfile]) -> [String] {
        guard let profile = profile(for: bundleIdentifier, in: profiles) else { return [] }
        return DictationVocabulary.terms(from: profile.vocabulary)
    }

    static func resolve(requestedMode: DictationMode,
                        bundleIdentifier: String?,
                        windowTitle: String? = nil,
                        profiles: [DictationAppProfile],
                        globalVocabulary: String,
                        globalLanguageIdentifier: String,
                        globalSnippets: String,
                        globalCorrectionRules: String,
                        globalCleansFillers: Bool) -> DictationAppProfileResolution {
        let profile = requestedMode == .automatic ? profile(for: bundleIdentifier, in: profiles) : nil
        let mode: DictationMode
        if requestedMode != .automatic {
            mode = requestedMode
        } else if let profile, profile.mode != .automatic {
            mode = profile.mode
        } else {
            mode = DictationMode.resolved(.automatic, bundleIdentifier: bundleIdentifier, windowTitle: windowTitle)
        }
        let vocabulary = DictationVocabulary.terms(
            from: (profile?.vocabulary ?? "") + "\n" + globalVocabulary)
        return DictationAppProfileResolution(
            appName: profile?.appName,
            mode: mode,
            vocabulary: vocabulary,
            languageIdentifier: profile?.languageIdentifier ?? globalLanguageIdentifier,
            snippets: profile?.snippets ?? globalSnippets,
            correctionRules: profile?.correctionRules ?? globalCorrectionRules,
            cleansFillers: profile?.cleansFillers ?? globalCleansFillers,
            writingStylePresetID: profile?.writingStylePresetID)
    }
}

struct DictationAppProfileResolution: Equatable {
    var appName: String?
    var mode: DictationMode
    var vocabulary: [String]
    var languageIdentifier: String
    var snippets: String
    var correctionRules: String
    var cleansFillers: Bool
    var writingStylePresetID: UUID?
}

enum DictationContextHintExtractor {
    private static let stopWords: Set<String> = [
        "about", "after", "again", "also", "and", "are", "been", "before", "being", "but",
        "can", "could", "did", "does", "for", "from", "get", "had", "has", "have", "her",
        "here", "him", "his", "how", "into", "its", "just", "like", "make", "more", "most",
        "not", "our", "out", "over", "please", "project", "same", "should", "some", "such", "than", "that",
        "the", "their", "them", "then", "there", "these", "they", "this", "those", "through",
        "under", "until", "very", "want", "was", "were", "what", "when", "where", "which",
        "while", "with", "would", "you", "your"
    ]

    static func extract(from text: String, limit: Int = 24) -> [String] {
        guard limit > 0,
              let expression = try? NSRegularExpression(pattern: #"[\p{L}_$][\p{L}\p{N}_$.-]{2,}"#) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<String>()
        var distinctiveHints: [String] = []
        var otherHints: [String] = []
        for match in expression.matches(in: text, range: range).reversed() {
            guard let wordRange = Range(match.range, in: text) else { continue }
            let word = String(text[wordRange]).trimmingCharacters(in: CharacterSet(charactersIn: ".-$"))
            guard word.count >= 3,
                  !stopWords.contains(word.lowercased()),
                  seen.insert(word.lowercased()).inserted else { continue }
            let distinctive = word.contains(where: \.isNumber) || word.contains("_") || word.contains(".") ||
                word.rangeOfCharacter(from: .uppercaseLetters) != nil
            guard distinctive || word.count >= 5 else { continue }
            if distinctive { distinctiveHints.append(word) }
            else { otherHints.append(word) }
        }
        return Array((distinctiveHints + otherHints).prefix(limit))
    }
}

enum DictationCodeFormatter {
    private static let doubleQuotePairRegex = try! NSRegularExpression(
        pattern: #"(?i)\bdouble\s+quote\s+(.+?)\s+double\s+quote\b"#)
    private static let singleQuotePairRegex = try! NSRegularExpression(
        pattern: #"(?i)\bsingle\s+quote\s+(.+?)\s+single\s+quote\b"#)
    private static let callSpaceRegex = try! NSRegularExpression(
        pattern: #"\b([A-Za-z_][A-Za-z0-9_]*)\s+([(\[])"#)
    private static let bracketNumberRegex = try! NSRegularExpression(
        pattern: #"(?i)\[\s*(zero|one|two|three|four|five|six|seven|eight|nine)\s*\]"#)
    private static let callKeywords: Set<String> = [
        "if", "else", "for", "while", "switch", "guard", "return", "catch", "case", "throw", "await", "try",
        "in", "is", "as", "let", "var", "func", "import", "where"
    ]
    private static let spokenDigits: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4",
        "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9"
    ]

    private static let compiledReplacements: [(NSRegularExpression, String)] = [
        (#"new\s+line"#, "\n"),
        (#"open\s+parenthesis"#, "("), (#"close\s+parenthesis"#, ")"),
        (#"open\s+bracket"#, "["), (#"close\s+bracket"#, "]"),
        (#"open\s+brace"#, "{"), (#"close\s+brace"#, "}"),
        (#"double\s+quote"#, "\""), (#"single\s+quote"#, "'"),
        (#"underscore"#, "_"), (#"backtick"#, "`"),
        (#"equals"#, "="), (#"arrow"#, "->"),
        (#"semicolon"#, ";"), (#"colon"#, ":"),
        (#"comma"#, ","), (#"dot"#, "."), (#"slash"#, "/"),
        (#"hyphen|dash"#, "-")
    ].compactMap { pattern, replacement in
        (try? NSRegularExpression(pattern: #"\b(?:"# + pattern + #")\b"#, options: [.caseInsensitive])).map { ($0, replacement) }
    }

    static func format(_ text: String) -> String {
        var result = text
        result = doubleQuotePairRegex.stringByReplacingMatches(
            in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "\"$1\"")
        result = singleQuotePairRegex.stringByReplacingMatches(
            in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "'$1'")
        for (expression, replacement) in compiledReplacements {
            let range = NSRange(result.startIndex..., in: result)
            result = expression.stringByReplacingMatches(in: result, range: range, withTemplate: replacement)
        }
        result = result.replacingOccurrences(of: #"[ \t]*\n[ \t]*"#, with: "\n", options: .regularExpression)
        result = result.replacingOccurrences(of: #"([(\[{])\s+"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\s+([)\]}])"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\s*_\s*"#, with: "_", options: .regularExpression)
        result = result.replacingOccurrences(of: #"(?<=[A-Za-z0-9_)\]])\s*\.\s*(?=[A-Za-z_])"#, with: ".", options: .regularExpression)
        result = result.replacingOccurrences(of: #"=\s+="#, with: "==", options: .regularExpression)
        result = result.replacingOccurrences(of: #"!\s+="#, with: "!=", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\+\s+="#, with: "+=", options: .regularExpression)
        result = result.replacingOccurrences(of: #"-\s+="#, with: "-=", options: .regularExpression)
        result = result.replacingOccurrences(of: #"(?<=\s|^)-\s+-\s*(?=[A-Za-z-])"#, with: "--", options: .regularExpression)
        for match in bracketNumberRegex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
            guard let whole = Range(match.range, in: result),
                  let wordRange = Range(match.range(at: 1), in: result),
                  let digit = spokenDigits[result[wordRange].lowercased()] else { continue }
            result.replaceSubrange(whole, with: "[\(digit)]")
        }
        for match in callSpaceRegex.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
            guard let whole = Range(match.range, in: result),
                  let idRange = Range(match.range(at: 1), in: result),
                  let bracketRange = Range(match.range(at: 2), in: result) else { continue }
            let identifier = String(result[idRange])
            guard !callKeywords.contains(identifier.lowercased()) else { continue }
            result.replaceSubrange(whole, with: identifier + String(result[bracketRange]))
        }
        return result.replacingOccurrences(of: #"[ \t]+([,.;:])"#, with: "$1", options: .regularExpression)
    }
}

enum DictationModeFormatter {
    private static let literalLinePhraseRegex = try! NSRegularExpression(
        pattern: #"(?i)\b(?:a|the)\s+new\s+line\b|\bnew\s+line\s+(?:of|in|for|on|at|with|to|from)\b"#)
    private static let paragraphCommandRegex = try! NSRegularExpression(
        pattern: #"(?i)([.!?,;:])?[ \t]*\bnew\s+paragraph\b[ \t]*[.,;:]*[ \t]*"#)
    private static let lineCommandRegex = try! NSRegularExpression(
        pattern: #"(?i)([.!?,;:])?[ \t]*\b(?:new\s+line|press\s+enter|hit\s+enter)\b[ \t]*[.,;:]*[ \t]*"#)

    static func format(_ text: String, mode: DictationMode) -> String {
        guard mode == .message || mode == .email else { return text }
        var result = text
        let paragraphBreak = mode == .email ? "\n\n" : "\n"
        result = replaceLineCommands(in: result, using: paragraphCommandRegex, breakString: paragraphBreak)
        result = replaceLineCommands(in: result, using: lineCommandRegex, breakString: "\n")
        return result.replacingOccurrences(of: #"[ \t]*\n[ \t]*"#, with: "\n", options: .regularExpression)
    }

    private static func replaceLineCommands(in text: String, using regex: NSRegularExpression, breakString: String) -> String {
        var result = text
        let ns = result as NSString
        let protected = literalLinePhraseRegex.matches(in: result, range: NSRange(location: 0, length: ns.length)).map(\.range)
        let matches = regex.matches(in: result, range: NSRange(location: 0, length: ns.length))
        for match in matches.reversed() {
            if protected.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) { continue }
            guard let whole = Range(match.range, in: result) else { continue }
            let sentenceEnd = match.range(at: 1).location != NSNotFound
                ? (Range(match.range(at: 1), in: result).map { String(result[$0]) } ?? "")
                : ""
            result.replaceSubrange(whole, with: sentenceEnd + breakString)
        }
        return result
    }
}

enum DictationTranscriptProcessor {
    static func process(_ raw: String, mode: DictationMode, snippets: String,
                        applyCorrections: Bool = true, cleanupFillers: Bool = false,
                        correctionRules: String = "", tone: DictationTone = .formal,
                        vocabulary: [String] = [], targetBundleIdentifier: String? = nil) -> String {
        let source = applyCorrections ? DictationBacktrack.apply(to: raw) : raw
        let snapped = vocabulary.isEmpty ? source : DictationVocabularySnapper.apply(source, terms: vocabulary)
        let corrected = DictationSnippetExpander.expandSegments(snapped, definitions: correctionRules)
        let lastFreeSegment = corrected.lastIndex { !$0.isProtected }
        let isTerminal = isTerminalApp(targetBundleIdentifier)
        let formatted = corrected.enumerated().flatMap { index, segment -> [DictationTextSegment] in
            guard !segment.isProtected else { return [segment] }
            let leading = segment.text.prefix(while: \.isWhitespace)
            let remainder = segment.text.dropFirst(leading.count)
            let trailing = remainder.reversed().prefix(while: \.isWhitespace).reversed()
            var text = String(remainder.dropLast(trailing.count))
            if cleanupFillers { text = DictationLocalCleanup.removeFillers(from: text, restoresCapitals: mode != .code) }
            if mode == .code {
                text = DictationCodeFormatter.format(text)
                text = DictationSmartFormatter.formatCodeAndTerminal(text, isTerminal: isTerminal)
            } else {
                text = DictationSmartFormatter.format(text)
                text = DictationModeFormatter.format(text, mode: mode)
                text = DictationStructureFormatter.format(text, mode: mode)
                if isTerminal { text = DictationSmartFormatter.formatCodeAndTerminal(text, isTerminal: true) }
                // Tone only drops the closing full stop at the very end of the dictation.
                if tone == .casual { text = index == lastFreeSegment ? tone.apply(to: text) : text }
                else { text = tone.apply(to: text) }
            }
            let leadingWhitespace = text.hasPrefix("\n") ? "" : String(leading)
            let trailingWhitespace = text.hasSuffix("\n") ? "" : String(trailing)
            let preservedWhitespace = leadingWhitespace + text + trailingWhitespace
            return DictationSnippetExpander.expandSegments(preservedWhitespace, definitions: snippets)
        }
        return formatted.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isTerminalApp(_ bundleIdentifier: String?) -> Bool {
        guard let bundle = bundleIdentifier?.lowercased(), !bundle.isEmpty else { return false }
        return bundle == "com.apple.terminal" || bundle.contains("iterm") ||
            bundle.contains("ghostty") || bundle.contains("warp") ||
            bundle.contains("alacritty") || bundle.contains("kitty")
    }
}

enum DictationCorrectionRules {
    static func validation(for rules: String) -> (validCount: Int, invalidLines: [Int]) {
        DictationSnippetExpander.validation(for: rules)
    }

    /// Corrects complete words or phrases with local rules before formatting and snippet expansion.
    static func apply(to text: String, rules: String) -> String {
        DictationSnippetExpander.expand(text, definitions: rules)
    }
}

struct DictationCorrectionLearningSuggestion: Equatable {
    let recognized: String
    let corrected: String
}

/// Offers learning only for a single explicit, user-made word replacement.
/// It never saves transcript text or learns automatically.
enum DictationCorrectionLearning {
    private static let commonWords: Set<String> = [
        "about", "after", "again", "also", "and", "any", "are", "back", "because", "been",
        "before", "being", "but", "can", "could", "did", "does", "doing", "down", "each",
        "even", "few", "for", "from", "get", "got", "had", "has", "have", "her", "here",
        "him", "his", "how", "into", "just", "know", "like", "make", "many", "more", "most",
        "much", "must", "near", "need", "new", "not", "now", "off", "old", "once", "only",
        "other", "our", "out", "over", "own", "same", "should", "some", "such", "than", "that",
        "the", "their", "them", "then", "there", "these", "they", "this", "those", "through",
        "too", "under", "until", "very", "want", "was", "way", "were", "what", "when", "where",
        "which", "while", "who", "why", "will", "with", "would", "you", "your"
    ]

    static func suggestion(from original: String, to edited: String) -> DictationCorrectionLearningSuggestion? {
        let before = words(in: original)
        let after = words(in: edited)
        guard before.count == after.count, !before.isEmpty else { return nil }

        var changed: (String, String)?
        for (old, new) in zip(before, after) where !equivalent(old, new) {
            guard changed == nil else { return nil }
            changed = (old, new)
        }
        guard let (recognized, corrected) = changed,
              recognized.count >= 3, corrected.count >= 3,
              !commonWords.contains(recognized.lowercased()),
              !commonWords.contains(corrected.lowercased()) else { return nil }
        return DictationCorrectionLearningSuggestion(recognized: recognized, corrected: corrected)
    }

    private static func words(in text: String) -> [String] {
        text.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    private static func equivalent(_ lhs: String, _ rhs: String) -> Bool {
        lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}

enum DictationSnippetExpander {
    private struct Match {
        let range: NSRange
        let cueLength: Int
        let definitionIndex: Int
        let replacement: String
        let punctuation: String
    }

    static func validation(for definitions: String) -> (validCount: Int, invalidLines: [Int]) {
        var validCount = 0
        var invalidLines: [Int] = []
        var seenCues = Set<String>()
        for (offset, rawLine) in definitions.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.components(separatedBy: "=>")
            let cue = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let replacement = parts.dropFirst().joined(separator: "=>").trimmingCharacters(in: .whitespacesAndNewlines)
            let key = cue.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            let hasValidPattern = !cue.isEmpty && (try? NSRegularExpression(pattern: boundaryPattern(for: cue))) != nil
            if parts.count >= 2, hasValidPattern, !replacement.isEmpty, seenCues.insert(key).inserted {
                validCount += 1
            } else {
                invalidLines.append(offset + 1)
            }
        }
        return (validCount, invalidLines)
    }

    /// Lines use `spoken cue => expanded text`; only complete word or phrase matches expand.
    static func expand(_ text: String, definitions: String) -> String {
        expandSegments(text, definitions: definitions).map(\.text).joined()
    }

    /// Replacement text is protected so later rules or formatting never reinterpret what the user inserted.
    static func expandSegments(_ text: String, definitions: String) -> [DictationTextSegment] {
        let snippets = definitions
            .split(whereSeparator: \.isNewline)
            .compactMap { line -> (String, String)? in
                let parts = line.components(separatedBy: "=>")
                guard parts.count >= 2 else { return nil }
                let cue = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let replacement = parts.dropFirst().joined(separator: "=>").trimmingCharacters(in: .whitespacesAndNewlines)
                return cue.isEmpty || replacement.isEmpty ? nil : (cue, replacement)
            }
            .reduce(into: [(String, String)]()) { unique, snippet in
                let alreadyPresent = unique.contains {
                    $0.0.compare(snippet.0, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                }
                if !alreadyPresent { unique.append(snippet) }
            }
        let source = text as NSString
        let fullRange = NSRange(location: 0, length: source.length)
        var matches: [Match] = []
        for (definitionIndex, (cue, replacement)) in snippets.enumerated() {
            guard let expression = try? NSRegularExpression(
                pattern: boundaryPattern(for: cue) + "([,.;:!?])?",
                options: [.caseInsensitive]) else { continue }
            for match in expression.matches(in: text, range: fullRange) {
                let punctuationRange = match.range(at: 1)
                let punctuation = punctuationRange.location == NSNotFound || punctuationRange.length == 0
                    ? ""
                    : source.substring(with: punctuationRange)
                matches.append(Match(range: match.range,
                                     cueLength: match.range.length - punctuationRange.length,
                                     definitionIndex: definitionIndex,
                                     replacement: replacement,
                                     punctuation: punctuation))
            }
        }

        matches.sort {
            if $0.range.location != $1.range.location { return $0.range.location < $1.range.location }
            if $0.cueLength != $1.cueLength { return $0.cueLength > $1.cueLength }
            return $0.definitionIndex < $1.definitionIndex
        }
        var selected: [Match] = []
        var consumedUntil = 0
        for match in matches where match.range.location >= consumedUntil {
            selected.append(match)
            consumedUntil = NSMaxRange(match.range)
        }
        guard !selected.isEmpty else { return [DictationTextSegment(text: text, isProtected: false)] }

        var segments: [DictationTextSegment] = []
        var cursor = 0
        for match in selected {
            if match.range.location > cursor {
                segments.append(DictationTextSegment(
                    text: source.substring(with: NSRange(location: cursor, length: match.range.location - cursor)),
                    isProtected: false))
            }
            var replacement = expandDynamicVariables(in: match.replacement)
            if !match.punctuation.isEmpty, let last = replacement.last, ".!?".contains(last) {
                replacement.removeLast()
            }
            segments.append(DictationTextSegment(text: replacement + match.punctuation, isProtected: true))
            cursor = NSMaxRange(match.range)
        }
        if cursor < source.length {
            segments.append(DictationTextSegment(text: source.substring(from: cursor), isProtected: false))
        }
        return segments
    }

    /// Expands dynamic tags like {date}, {time}, {datetime}, {iso}, {year}, {month}, {day}, {weekday}, {uuid}, and {clipboard}.
    static func expandDynamicVariables(in template: String, now: Date = Date()) -> String {
        guard template.contains("{") else { return template }
        var result = template
        if result.contains("{date}") {
            let formatter = DateFormatter()
            formatter.dateStyle = .long
            formatter.timeStyle = .none
            result = result.replacingOccurrences(of: "{date}", with: formatter.string(from: now))
        }
        if result.contains("{time}") {
            let formatter = DateFormatter()
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            result = result.replacingOccurrences(of: "{time}", with: formatter.string(from: now))
        }
        if result.contains("{datetime}") {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
            result = result.replacingOccurrences(of: "{datetime}", with: formatter.string(from: now))
        }
        if result.contains("{iso}") {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withFullDate]
            result = result.replacingOccurrences(of: "{iso}", with: formatter.string(from: now))
        }
        if result.contains("{year}") {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy"
            result = result.replacingOccurrences(of: "{year}", with: formatter.string(from: now))
        }
        if result.contains("{month}") {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMMM"
            result = result.replacingOccurrences(of: "{month}", with: formatter.string(from: now))
        }
        if result.contains("{day}") {
            let formatter = DateFormatter()
            formatter.dateFormat = "d"
            result = result.replacingOccurrences(of: "{day}", with: formatter.string(from: now))
        }
        if result.contains("{weekday}") {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE"
            result = result.replacingOccurrences(of: "{weekday}", with: formatter.string(from: now))
        }
        if result.contains("{uuid}") {
            result = result.replacingOccurrences(of: "{uuid}", with: UUID().uuidString.lowercased())
        }
        if result.contains("{clipboard}") {
            let clip = NSPasteboard.general.string(forType: .string) ?? ""
            result = result.replacingOccurrences(of: "{clipboard}", with: clip)
        }
        return result
    }

    private static func boundaryPattern(for cue: String) -> String {
        "(?<![\\p{L}\\p{N}_])" + NSRegularExpression.escapedPattern(for: cue) + "(?![\\p{L}\\p{N}_])"
    }
}

struct DictationTextSegment {
    let text: String
    let isProtected: Bool
}

enum DictationVocabulary {
    static func terms(from source: String) -> [String] {
        let candidates = source
            .split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var seen = Set<String>()
        return candidates.filter { term in
            seen.insert(term.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)).inserted
        }
    }

    static func encode(_ terms: [String]) -> String {
        terms.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

/// Plain-text word lists for sharing vocabulary with other apps: one term per line on export;
/// lines or commas on import. Imports either fit entirely or change nothing.
enum DictationWordList {
    static let maximumFileBytes = 1_024 * 1_024
    static let maximumTermLength = 128

    struct MergeResult: Equatable {
        var terms: [String]
        var added: Int
        var duplicates: Int
        var invalid: Int
    }

    enum ImportError: LocalizedError, Equatable {
        case fileTooLarge, notText, noTerms, tooManyTerms(limit: Int)

        var errorDescription: String? {
            switch self {
            case .fileTooLarge: "The word list is larger than 1 MB."
            case .notText: "The file isn’t UTF-8 text."
            case .noTerms: "The file has no words or phrases to add."
            case .tooManyTerms(let limit): "Adding these words would exceed the \(limit)-word limit. Nothing was changed."
            }
        }
    }

    static func export(_ terms: [String]) -> Data {
        let body = DictationVocabulary.encode(terms)
        return Data((body.isEmpty ? "" : body + "\n").utf8)
    }

    static func merge(_ data: Data, into existing: [String],
                      limit: Int = DictatorPersonalDataBackup.maximumVocabularyTerms) throws -> MergeResult {
        guard data.count <= maximumFileBytes else { throw ImportError.fileTooLarge }
        guard var text = String(data: data, encoding: .utf8) else { throw ImportError.notText }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let candidates = text
            .split(whereSeparator: { $0 == "," || $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !candidates.isEmpty else { throw ImportError.noTerms }

        var seen = Set(existing.map(key))
        var result = MergeResult(terms: existing, added: 0, duplicates: 0, invalid: 0)
        for term in candidates {
            guard term.count <= maximumTermLength else { result.invalid += 1; continue }
            guard seen.insert(key(term)).inserted else { result.duplicates += 1; continue }
            result.terms.append(term)
            result.added += 1
        }
        guard result.terms.count <= limit else { throw ImportError.tooManyTerms(limit: limit) }
        return result
    }

    private static func key(_ term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

enum DictationContextHints {
    static let maximumCount = 100
    /// Keep Dictator's own name, and tech names people say constantly, in the recognizer vocabulary.
    /// Real dictation history showed "Vercel" arriving as "Vercell"; a one-letter-off capitalized
    /// name is snapped back by `DictationVocabularySnapper`. Custom words rank ahead of these.
    static let builtInWords = [
        "Dictator", "Claude Code", "Codex", "Claude", "Cursor", "Gemini", "Antigravity",
        "WhisperKit", "Vercel", "Cloudflare", "GitHub", "TypeScript", "JavaScript",
        "ChatGPT", "OpenAI", "Supabase", "Xcode", "macOS",
    ]

    static func prioritized(
        customWords: [String],
        modeHints: [String] = [],
        nearbyHints: [String] = [],
        learnedWords: [String] = [],
        limit: Int = maximumCount
    ) -> [String] {
        guard limit > 0 else { return [] }
        let boundedLimit = min(limit, maximumCount)
        let groups = [customWords, modeHints, nearbyHints, learnedWords]
        var seen = Set<String>()
        var result: [String] = []
        result.reserveCapacity(boundedLimit)

        for group in groups {
            for candidate in group {
                let term = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !term.isEmpty else { continue }
                let key = term.folding(options: [.caseInsensitive, .diacriticInsensitive],
                                       locale: Locale(identifier: "en_US_POSIX"))
                guard seen.insert(key).inserted else { continue }
                result.append(term)
                if result.count == boundedLimit { return result }
            }
        }
        return result
    }
}

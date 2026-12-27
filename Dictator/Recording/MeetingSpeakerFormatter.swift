import Foundation

/// Pure formatting helpers for speaker-labeled meeting transcripts without external downloads.
enum MeetingSpeakerFormatter {
    private static let speakerLineRegex = try! NSRegularExpression(
        pattern: #"^\s*\*{0,2}([A-Za-z][A-Za-z0-9 ._-]{0,31})\*{0,2}:(?:\s+|$)"#
    )

    /// Returns unique speaker labels in order of first appearance (e.g., `["Speaker 1", "Speaker 2"]`).
    static func detectedSpeakers(in transcript: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for rawLine in transcript.components(separatedBy: .newlines) {
            let nsLine = rawLine as NSString
            let range = NSRange(location: 0, length: nsLine.length)
            guard let match = speakerLineRegex.firstMatch(in: rawLine, options: [], range: range),
                  match.numberOfRanges > 1 else { continue }
            let label = nsLine.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespaces)
            guard !label.isEmpty else { continue }
            let key = label.lowercased()
            if seen.insert(key).inserted {
                result.append(label)
            }
        }
        return result
    }

    /// Replaces leading whole-label `oldLabel:` prefixes across all transcript lines.
    static func renameSpeaker(in transcript: String, from oldLabel: String, to newLabel: String) -> String {
        let oldTrimmed = cleanLabel(oldLabel)
        let newTrimmed = cleanLabel(newLabel)
        guard !oldTrimmed.isEmpty, !newTrimmed.isEmpty, oldTrimmed != newTrimmed else { return transcript }

        let escaped = NSRegularExpression.escapedPattern(for: oldTrimmed)
        guard let regex = try? NSRegularExpression(
            pattern: #"^(\s*\*{0,2})"# + escaped + #"(\*{0,2}:(?:\s|$))"#
        ) else {
            return transcript
        }

        // Preserve original line break characters where present by scanning line ranges.
        let nsTranscript = transcript as NSString
        var output = ""
        var index = 0
        while index < nsTranscript.length {
            let lineRange = nsTranscript.lineRange(for: NSRange(location: index, length: 0))
            let rawSegment = nsTranscript.substring(with: lineRange)
            var contentEnd = lineRange.length
            let nsSegment = rawSegment as NSString
            while contentEnd > 0 {
                let ch = nsSegment.character(at: contentEnd - 1)
                if ch == 10 || ch == 13 { contentEnd -= 1 } else { break }
            }
            let lineContent = nsSegment.substring(to: contentEnd)
            let newlineSuffix = nsSegment.substring(from: contentEnd)
            let matchRange = NSRange(location: 0, length: (lineContent as NSString).length)
            if regex.firstMatch(in: lineContent, options: [], range: matchRange) != nil {
                let replaced = regex.stringByReplacingMatches(
                    in: lineContent,
                    options: [],
                    range: matchRange,
                    withTemplate: "$1" + NSRegularExpression.escapedTemplate(for: newTrimmed) + "$2"
                )
                output += replaced + newlineSuffix
            } else {
                output += rawSegment
            }
            index = NSMaxRange(lineRange)
        }
        return output
    }

    /// Labels unlabelled speaker turns (`Speaker 1:`, `Speaker 2:`) by paragraph/turn break.
    static func formatSpeakerTurns(in transcript: String,
                                   defaultLabel: String = "Speaker 1",
                                   alternateLabel: String = "Speaker 2") -> String {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, detectedSpeakers(in: trimmed).isEmpty else { return transcript }

        var blocks = trimmed
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if blocks.count == 1 {
            let singleLines = blocks[0]
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            if singleLines.count > 1 {
                blocks = singleLines
            }
        }

        let labeled = blocks.enumerated().map { offset, block in
            let speaker = offset.isMultiple(of: 2) ? defaultLabel : alternateLabel
            return "\(speaker): \(block)"
        }
        return labeled.joined(separator: "\n\n")
    }

    private static func cleanLabel(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix(":") {
            trimmed.removeLast()
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return trimmed
    }
}

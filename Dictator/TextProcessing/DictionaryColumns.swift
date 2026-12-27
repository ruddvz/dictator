import Foundation

/// Words set like a dictionary: under their first letter, in columns that end at about the same
/// height. Only the arranging, so it can be tested without a window.
enum DictionaryColumns {
    struct Entry: Equatable, Identifiable, Sendable {
        var letter: String
        var words: [String]
        var id: String { letter }
    }

    /// How many lines of words a letterhead takes up.
    static let letterheadLines = 3

    /// "Émile" stands under E; anything that doesn't start with a letter stands under #, at the end.
    static func letter(for word: String) -> String {
        guard let first = word.trimmingCharacters(in: .whitespaces).first, first.isLetter else { return "#" }
        return String(first).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).uppercased()
    }

    static func entries(_ words: [String]) -> [Entry] {
        Dictionary(grouping: words, by: letter(for:))
            .map { Entry(letter: $0.key, words: $0.value.sorted { $0.localizedStandardCompare($1) == .orderedAscending }) }
            .sorted {
                if $0.letter == "#" || $1.letter == "#" { return $0.letter != "#" }
                return $0.letter.localizedStandardCompare($1.letter) == .orderedAscending
            }
    }

    /// The entries in order, down one column and on to the next, with the tallest column as short as
    /// it can be. A letter is never split.
    static func columns(_ entries: [Entry], count: Int) -> [[Entry]] {
        guard !entries.isEmpty else { return [] }
        let count = max(1, min(count, entries.count))
        let heights = entries.map { $0.words.count + letterheadLines }
        var low = heights.max() ?? 1
        var high = heights.reduce(0, +)
        while low < high {
            let middle = (low + high) / 2
            if fill(entries, heights, cap: middle).count <= count { high = middle } else { low = middle + 1 }
        }
        return fill(entries, heights, cap: low)
    }

    private static func fill(_ entries: [Entry], _ heights: [Int], cap: Int) -> [[Entry]] {
        var columns: [[Entry]] = [[]]
        var height = 0
        for (entry, tall) in zip(entries, heights) {
            if height + tall > cap, !columns[columns.count - 1].isEmpty {
                columns.append([])
                height = 0
            }
            columns[columns.count - 1].append(entry)
            height += tall
        }
        return columns
    }
}

import Foundation

/// The title your word count has earned. It is for fun: it unlocks nothing and nothing is lost
/// without it. Counted from the usage ledger, so it stays on this Mac like the rest of it.
struct SpeakerRank: Equatable, Sendable {
    var title: String
    /// Words it takes.
    var words: Int

    static let all = [
        SpeakerRank(title: "Soft-spoken", words: 0),
        SpeakerRank(title: "Spokesperson", words: 1_000),
        SpeakerRank(title: "Orator", words: 5_000),
        SpeakerRank(title: "Head of Statements", words: 10_000),
        SpeakerRank(title: "Prime Speaker", words: 25_000),
        SpeakerRank(title: "Commander in Speech", words: 50_000),
        SpeakerRank(title: "Dictator for Life", words: 100_000),
    ]

    static func current(words: Int) -> SpeakerRank { all.last { words >= $0.words } ?? all[0] }

    /// The next one up, or nil at the top.
    static func next(words: Int) -> SpeakerRank? { all.first { words < $0.words } }

    /// "2,520 words to Commander in Speech".
    static func progress(words: Int) -> String {
        guard let next = next(words: words) else { return "There is no higher office." }
        let left = next.words - words
        return "\(left.formatted()) \(left == 1 ? "word" : "words") to \(next.title)"
    }
}

import Foundation

/// Dictator's sense of humour, kept in one place. The joke is always the same one: a dictator is
/// someone who dictates, and here that is you. It is dry, it is short, and it never costs the
/// reader anything.
///
/// Rules (docs/DESIGN_SYSTEM.md › Voice): play only where nothing is at stake, such as greetings,
/// empty states and milestones, and always beside a plain sentence that says what to do. Errors,
/// permissions, privacy, deletes and buttons stay literal. Never joke about real dictators.
enum Wording {
    static let tagline = "The only dictator that takes orders."

    /// A line for the day: the same one all day, a new one tomorrow.
    static let dailyLines = [
        "Your word is law.",
        "Say the word.",
        "The floor is yours.",
        "Dictate your terms.",
        "Have the last word.",
        "Consider it written.",
        "Speak your mind.",
    ]

    static func today(_ now: Date = Date(), calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        return dailyLines[day % dailyLines.count]
    }

    /// While the words are being worked out, everywhere it is said.
    static let writing = "Taking it down…"
}

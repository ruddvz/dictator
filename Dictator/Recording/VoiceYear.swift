import Foundation

/// Your year drawn as one voice: a bar for every day, as tall as you were talkative. Only the maths,
/// so it can be tested without a window; `VoiceYearChart` draws it.
struct VoiceYear: Equatable, Sendable {
    struct Day: Equatable, Sendable {
        var date: Date
        var words: Int
        /// 0…1: how tall the bar stands. 0 is a day without a word.
        var level: Double
    }

    struct Month: Equatable, Sendable {
        /// The day its name stands over.
        var index: Int
        var name: String
    }

    /// A new user sees this much, so the first bars have a season around them and not a year.
    static let shortest = 91
    static let longest = 365

    var days: [Day]
    var months: [Month]

    var isWholeYear: Bool { days.count >= Self.longest }
    var spokenDays: Int { days.filter { $0.words > 0 }.count }

    /// `words` holds the words of each day, by the start of that day.
    init(words: [Date: Int], now: Date = Date(), calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let first = words.filter { $0.value > 0 && $0.key <= today }.keys.min() ?? today
        let span = (calendar.dateComponents([.day], from: first, to: today).day ?? 0) + 1
        let count = min(Self.longest, max(Self.shortest, span))
        let dates = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0 - count + 1, to: today) }
        let most = max(1, dates.map { words[$0] ?? 0 }.max() ?? 1)
        days = dates.map { date in
            let words = max(0, words[date] ?? 0)
            // Eased, so one long day doesn't flatten all the others.
            return Day(date: date, words: words, level: words == 0 ? 0 : pow(Double(words) / Double(most), 0.6))
        }
        months = Self.months(dates, calendar: calendar)
    }

    /// Each month's name at its first day. A month with too few days left to hold its name goes without.
    private static func months(_ dates: [Date], calendar: Calendar) -> [Month] {
        var style = Date.FormatStyle.dateTime.month(.abbreviated)
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        var starts: [Int] = []
        for (index, date) in dates.enumerated()
        where index == 0 || !calendar.isDate(date, equalTo: dates[index - 1], toGranularity: .month) {
            starts.append(index)
        }
        let room = max(4, dates.count / 24)
        return starts.enumerated().compactMap { order, start in
            let end = order + 1 < starts.count ? starts[order + 1] : dates.count
            return end - start >= room ? Month(index: start, name: dates[start].formatted(style)) : nil
        }
    }
}

extension UsageLedger {
    /// Words by day, for `VoiceYear`.
    func dailyWords(calendar: Calendar = .current) -> [Date: Int] {
        var words: [Date: Int] = [:]
        for (key, usage) in days {
            if let date = Self.date(for: key, calendar: calendar) { words[calendar.startOfDay(for: date)] = usage.words }
        }
        return words
    }
}

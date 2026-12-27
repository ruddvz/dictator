import SwiftUI

/// Lifetime numbers from the local usage ledger: pace, cleanup, words, where you dictate and
/// your streak. Counts only; everything stays on this Mac.
struct InsightsView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmReset = false

    private var ledger: UsageLedger { model.usageLedger }

    private var subtitle: String {
        let base = "Every word, on the record. Counted by day and kept on this Mac."
        guard ledger.totalDictations == 0 else { return base }
        return base + (model.savesDictationHistory
                       ? " Finish a dictation and your numbers start here."
                       : " Insights are recorded only while saving history is on in Settings.")
    }

    var body: some View {
        ScrollView {
            PageColumn(maxWidth: Theme.homeWidth) {
                PageHeader(title: "Insights", subtitle: subtitle)
                VStack(spacing: Theme.stackGap) {
                    figures.reveal(1)
                    daysCard.reveal(2)
                }
                VoiceProfileSection(profile: VoiceProfile(entries: model.dictationHistory, ledger: ledger),
                                    savesHistory: model.savesDictationHistory)
                    .reveal(3)
                categoriesCard.reveal(4)
                if ledger.totalDictations > 0 {
                    Button("Reset insights…") { confirmReset = true }
                        .buttonStyle(.plain)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                        .confirmationDialog("Reset insights?", isPresented: $confirmReset) {
                            Button("Reset", role: .destructive) { model.resetUsageInsights() }
                        } message: {
                            Text("Clears these totals and your streak. History is not changed.")
                        }
                }
            }
        }
    }

    // MARK: Figures

    /// The words on a stage, and the four figures that explain them beside it.
    private var figures: some View {
        HStack(spacing: Theme.stackGap) {
            wordsStage
            VStack(spacing: Theme.stackGap) {
                HStack(spacing: Theme.stackGap) {
                    paceCard
                    dictationsCard
                }
                HStack(spacing: Theme.stackGap) {
                    cleanedCard
                    streakCard
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var wordsStage: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.s3) {
                Text(wordsLabel)
                    .font(.hkCaption.weight(.medium))
                    .foregroundStyle(Theme.stageInk2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(SpeakerRank.current(words: ledger.totalWords).title)
                    .font(.hkCardTitle)
                    .tracking(-0.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .help(SpeakerRank.progress(words: ledger.totalWords))
            }
            Spacer(minLength: Theme.s6)
            CountingNumber(value: ledger.totalWords, delay: 0.15)
                .font(.hkFigureHero)
                .tracking(-3)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Text(summaryLine)
                .font(.hkCallout)
                .foregroundStyle(Theme.stageInk2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.s1)
            if ledger.totalWords > 0 {
                Text(SpeakerRank.progress(words: ledger.totalWords))
                    .font(.hkCaption)
                    .foregroundStyle(Theme.stageInk2)
                    .padding(.top, Theme.s1)
            }
        }
        .padding(Theme.cardPaddingL)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .stage { SilkView(pattern: .insights) }
        .accessibilityElement(children: .combine)
    }

    private var paceCard: some View {
        let wpm = ledger.wordsPerMinute ?? 0
        let ratio = Double(wpm) / Double(UsageLedger.typingWordsPerMinute)
        return Metric(label: "Words a minute", value: wpm == 0 ? "–" : wpm.formatted(),
                      detail: wpm == 0 ? "Not measured yet"
                          : ratio.formatted(.number.precision(.fractionLength(1))) + "× typing speed")
            .help("Compared with typing at about \(UsageLedger.typingWordsPerMinute) words per minute")
    }

    private var dictationsCard: some View {
        let count = ledger.totalDictations
        return Metric(label: "Dictations", value: count.formatted(),
                      detail: count == 0 ? "None yet" : "About \((ledger.totalWords / count).formatted()) words each")
    }

    private var cleanedCard: some View {
        Metric(label: "Words cleaned up", value: ledger.wordsCleaned.formatted(), detail: "Fillers and corrections")
            .help("Fillers, spoken corrections and your rules, fixed on this Mac.")
    }

    private var streakCard: some View {
        let longest = ledger.longestStreak()
        return Metric(label: "Days in a row", value: ledger.currentStreak().formatted(),
                      detail: longest == 0 ? "Starts with your first" : "Your longest is \(longest)")
    }

    private var wordsLabel: String {
        guard let change = ledger.monthChange() else { return "Words dictated" }
        let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
        return "Words dictated, \(change >= 0 ? "up" : "down") \(percent) this month"
    }

    private var summaryLine: String {
        guard ledger.totalWords > 0 else { return "Hold your shortcut and talk. They add up here." }
        guard let saved = VoiceProfile.timeSavedFigure(minutes: VoiceProfile.minutesSaved(ledger: ledger)) else {
            return bookComparison
        }
        return bookComparison + " About \(saved) saved over typing."
    }

    private var bookComparison: String {
        let words = ledger.totalWords
        let books = Double(words) / Double(UsageLedger.wordsPerBook)
        if books >= 1 { return "That's about \(books.formatted(.number.precision(.fractionLength(0...1)))) novels' worth." }
        let pages = words / 300
        return pages >= 1 ? "That's about \(pages) page\(pages == 1 ? "" : "s") of a novel." : "Your first page is on its way."
    }

    // MARK: Cards

    private var categoriesCard: some View {
        let categories = ledger.categories
        return InsightCard {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("Where you dictate")
                Spacer()
                if !categories.isEmpty {
                    Text("\(categories.count) of \(UsageCategory.allCases.count) kinds")
                        .font(.hkCaption.monospacedDigit()).foregroundStyle(Theme.ink2)
                }
            }
            if categories.isEmpty {
                Text("Shows up after your first dictation.").font(.hkCaption).foregroundStyle(Theme.ink2)
            }
            ForEach(Array(categories.enumerated()), id: \.element.category) { rank, item in
                CategoryBar(category: item.category, words: item.words, share: item.share, order: rank)
            }
            if !categories.isEmpty {
                Text("Older dictations, from before Insights, count as Other.")
                    .font(.hkCaption).foregroundStyle(Theme.ink2)
            }
        }
    }

    private var daysCard: some View {
        let counts = ledger.dailyCounts()
        let active = counts.values.filter { $0 > 0 }.count
        return InsightCard {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("Your days")
                Spacer()
                Text(active == 0 ? "One square a day" : "Dictated on \(active.formatted()) day\(active == 1 ? "" : "s")")
                    .font(.hkCaption.monospacedDigit()).foregroundStyle(Theme.ink2)
            }
            // As many weeks as the width holds, up to a year.
            GeometryReader { geo in
                InsightsHeatmap(counts: counts, weeks: InsightsHeatmap.weeks(fitting: geo.size.width))
            }
            .frame(height: InsightsHeatmap.height)
            HStack(spacing: Theme.s1) {
                Spacer()
                Text("Less").font(.hkMeta).foregroundStyle(Theme.ink2)
                ForEach(0..<InsightsHeatmap.levels.count, id: \.self) { index in
                    RoundedRectangle(cornerRadius: InsightsHeatmap.radius, style: .continuous)
                        .fill(InsightsHeatmap.fill(level: index))
                        .overlay(RoundedRectangle(cornerRadius: InsightsHeatmap.radius, style: .continuous)
                            .strokeBorder(index == 0 ? Theme.hairline : Color.clear, lineWidth: Theme.hairlineWidth))
                        .frame(width: Theme.iconXS, height: Theme.iconXS)
                }
                Text("More").font(.hkMeta).foregroundStyle(Theme.ink2)
            }
            .accessibilityHidden(true)
        }
    }
}

/// "Your voice": cards that unlock one at a time, with an honest count before the first.
private struct VoiceProfileSection: View {
    var profile: VoiceProfile
    var savesHistory: Bool

    var body: some View {
        PageSection("Your voice") {
            if !profile.unlockedCards.isEmpty {
                Text("\(profile.unlockedCards.count) of \(VoiceProfile.Card.allCases.count) cards")
                    .font(.hkCaption.monospacedDigit()).foregroundStyle(Theme.ink2)
            }
        } content: {
            if profile.unlockedCards.isEmpty {
                lockedIntro
            } else {
                CardGrid(items: VoiceProfile.Card.allCases.map(VoiceCardItem.init), columns: 2) { item in
                    let card = item.card
                    if profile.isUnlocked(card) { VoiceTile(title: card.title) { content(card) } }
                    else { LockedTile(card: card, remaining: card.unlocksAt - profile.dictations) }
                }
                Text("Read from your last \(profile.historyCount) saved dictation\(profile.historyCount == 1 ? "" : "s") on this Mac.")
                    .font(.hkCaption).foregroundStyle(Theme.ink2)
            }
        }
    }

    private var lockedIntro: some View {
        let done = min(profile.dictations, VoiceProfile.firstUnlock)
        return InsightCard {
            Text(savesHistory
                 ? "After \(VoiceProfile.firstUnlock) dictations, Dictator sketches how you talk: your pace, what cleanup fixes, when you talk most and the phrase you say most. It's read from the history on this Mac and goes nowhere else."
                 : "Your voice is read from the history on this Mac. Turn on saving history in Settings to build it.")
                .font(.hkBody)
                .fixedSize(horizontal: false, vertical: true)
            if savesHistory {
                ProgressStrip(progress: Double(done) / Double(VoiceProfile.firstUnlock))
                Text("\(done) of \(VoiceProfile.firstUnlock) dictations so far")
                    .font(.hkCaption.monospacedDigit()).foregroundStyle(Theme.ink2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func content(_ card: VoiceProfile.Card) -> some View {
        switch card {
        case .pace:
            if let pace = profile.pace, let wpm = profile.wordsPerMinute {
                headline(pace.rawValue, detail: "\(wpm) words a minute. \(pace.detail)")
            } else {
                headline("Not measured yet", detail: "Pace needs dictations with recorded microphone time.")
            }
        case .cleanup:
            headline("\(profile.fillersRemoved.formatted()) filler\(profile.fillersRemoved == 1 ? "" : "s") removed",
                     detail: profile.mostCorrected.map { "Fixed most often: \($0.text), \(times($0.count))." }
                        ?? "No word has needed fixing yet.")
        case .peakHours:
            if let peak = profile.peakHours {
                headline(peak.timeOfDay.rawValue,
                         detail: "Most often \(peak.label), \(peak.share.formatted(.percent.precision(.fractionLength(0)))) of your dictations.")
            } else {
                headline("Not enough yet", detail: "Shows once there are \(VoiceProfile.minimumForPeakHours) dictations in history.")
            }
        case .phrase:
            if let phrase = profile.catchphrase {
                headline("“\(phrase.text)”", detail: "In \(phrase.count) of your last \(profile.historyCount) dictations.")
            } else {
                headline("Nothing repeats yet",
                         detail: "A phrase shows here once it's in \(VoiceProfile.minimumPhraseDictations) dictations.")
            }
        }
    }

    private func headline(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            Text(title).font(.hkDisplayBand).tracking(-0.35).lineLimit(2)
            Text(detail).font(.hkCallout).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func times(_ count: Int) -> String { count == 1 ? "once" : count == 2 ? "twice" : "\(count) times" }
}

private struct VoiceCardItem: Identifiable {
    var card: VoiceProfile.Card
    var id: VoiceProfile.Card { card }
}

private struct VoiceTile<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        InsightCard {
            SectionLabel(title: title)
            content
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LockedTile: View {
    var card: VoiceProfile.Card
    var remaining: Int

    var body: some View {
        InsightCard {
            SectionLabel(title: card.title)
            Label("In \(remaining) more dictation\(remaining == 1 ? "" : "s")", icon: .lock)
                .hushIconSize(Theme.iconS)
                .font(.hkCallout)
                .foregroundStyle(Theme.ink2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A thin hairline track with a sage fill.
private struct ProgressStrip: View {
    var progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.hairline)
                Capsule().fill(Theme.signal).frame(width: max(Theme.figureGap, geo.size.width * min(1, max(0, progress))))
            }
        }
        .frame(height: Theme.figureGap)
        .accessibilityHidden(true)
    }
}

private struct InsightCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.stackGap) { content }
            .padding(Theme.cardPaddingL)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .surface(.lifted)
    }
}

/// The serif title of a card on this page.
private struct CardTitle: View {
    var title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title).font(.hkDisplayBand).tracking(-0.35).accessibilityAddTraits(.isHeader)
    }
}

/// A figure on its own card: what it counts, the number, and one line that puts it in proportion.
private struct Metric: View {
    var label: String
    var value: String
    var detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            Text(label)
                .font(.hkCaption.weight(.medium))
                .foregroundStyle(Theme.ink2)
            Text(value)
                .font(.hkFigureXL)
                .tracking(-0.9)
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .minimumScaleFactor(0.6)
                .padding(.top, Theme.s2)
            Text(detail)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
                .minimumScaleFactor(0.85)
        }
        .lineLimit(1)
        .padding(Theme.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .surface(.lifted)
        .accessibilityElement(children: .combine)
    }
}

/// Up to a year of days, one sage cell per day, deeper the more you dictated.
/// Empty days are sunk to the window's paper tone with a hairline edge, so they read in light and dark.
struct InsightsHeatmap: View {
    // Chart geometry: a year must fit the home column, so the cell is its own measure.
    static let cell: CGFloat = 15
    static let gap: CGFloat = Theme.s1
    static let radius: CGFloat = 3
    /// The month names above the weeks.
    static let labelHeight: CGFloat = 14
    static let height = labelHeight + gap + cell * 7 + gap * 6

    static func weeks(fitting width: CGFloat) -> Int {
        max(8, min(53, Int((width + gap) / (cell + gap))))
    }
    /// Sage strengths for 1–4 activity levels; level 0 is the empty cell.
    static let levels: [Double] = [0, 0.35, 0.6, 0.8, 1.0]

    var counts: [Date: Int]
    var weeks: Int
    var now = Date()

    static func fill(level: Int) -> AnyShapeStyle {
        level == 0 ? AnyShapeStyle(Theme.paper) : AnyShapeStyle(Theme.signal.opacity(levels[min(level, levels.count - 1)]))
    }

    private static func level(count: Int, max maxCount: Int) -> Int {
        guard count > 0 else { return 0 }
        let steps = Double(levels.count - 1)
        return max(1, min(levels.count - 1, Int((Double(count) / Double(maxCount) * steps).rounded(.up))))
    }

    /// Month names keyed by the week column each month first appears in. A name needs about three
    /// columns, so one that would run into the next month's is left out.
    static func monthLabels(weeks: Int, lastColumnStart: Date, calendar: Calendar) -> [Int: String] {
        var starts: [(column: Int, day: Date)] = []
        for column in 0..<weeks {
            guard let day = calendar.date(byAdding: .day, value: (column - weeks + 1) * 7, to: lastColumnStart) else { continue }
            if let last = starts.last, calendar.isDate(last.day, equalTo: day, toGranularity: .month) { continue }
            starts.append((column, day))
        }
        var labels: [Int: String] = [:]
        for (index, start) in starts.enumerated() {
            let end = index + 1 < starts.count ? starts[index + 1].column : weeks
            guard end - start.column >= 3 || (index == starts.count - 1 && end - start.column >= 2) else { continue }
            var style = Date.FormatStyle.dateTime.month(.abbreviated)
            style.calendar = calendar
            style.timeZone = calendar.timeZone
            labels[start.column] = start.day.formatted(style)
        }
        return labels
    }

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let weekdayOffset = (calendar.component(.weekday, from: today) - calendar.firstWeekday + 7) % 7
        let lastColumnStart = calendar.date(byAdding: .day, value: -weekdayOffset, to: today) ?? today
        let maxCount = max(1, counts.values.max() ?? 1)
        let months = Self.monthLabels(weeks: weeks, lastColumnStart: lastColumnStart, calendar: calendar)
        let firstDay = calendar.date(byAdding: .day, value: (1 - weeks) * 7, to: lastColumnStart) ?? today
        let activeDays = counts.filter { $0.value > 0 && $0.key >= firstDay && $0.key <= today }.count

        HStack(alignment: .top, spacing: Self.gap) {
            ForEach(0..<weeks, id: \.self) { column in
                VStack(spacing: Self.gap) {
                    Text(months[column] ?? "")
                        .font(.hkMeta)
                        .foregroundStyle(Theme.ink3)
                        .fixedSize()
                        .frame(width: Self.cell, height: Self.labelHeight, alignment: .leading)
                    ForEach(0..<7, id: \.self) { row in
                        let start = calendar.date(byAdding: .day, value: (column - weeks + 1) * 7, to: lastColumnStart) ?? today
                        let day = calendar.date(byAdding: .day, value: row, to: start) ?? today
                        let count = counts[day] ?? 0
                        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                        Group {
                            if day > today {
                                shape.fill(Color.clear)
                            } else {
                                shape.fill(Self.fill(level: Self.level(count: count, max: maxCount)))
                                    .overlay(shape.strokeBorder(count == 0 ? Theme.hairline : Color.clear, lineWidth: Theme.hairlineWidth))
                            }
                        }
                        .frame(width: Self.cell, height: Self.cell)
                        .help(day > today ? "" : "\(day.formatted(date: .abbreviated, time: .omitted)): \(count) dictation\(count == 1 ? "" : "s")")
                    }
                }
                .reveal(column / 4, distance: Theme.s1) // the weeks fill in left to right
            }
        }
        // One sentence instead of a stop for every day of the year.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dictation activity for the last \(weeks) weeks")
        .accessibilityValue("Dictated on \(activeDays) day\(activeDays == 1 ? "" : "s")")
    }
}

/// One kind of app and its share of your words: a sage bar that deepens along its length.
private struct CategoryBar: View {
    var category: UsageCategory
    var words: Int
    var share: Double
    var order: Int
    @State private var grown = false
    /// Chart geometry: names share one column, and so do the figures.
    private static let nameColumn: CGFloat = 132
    private static let wordsColumn: CGFloat = 84
    private static let shareColumn: CGFloat = 48

    var body: some View {
        HStack(spacing: Theme.s4) {
            HStack(spacing: Theme.s2) {
                SymbolGlyph(category.symbol, size: Theme.iconM)
                    .frame(width: Theme.iconL)
                    .foregroundStyle(Theme.signal)
                Text(category.rawValue).font(.hkBody).foregroundStyle(Theme.ink)
            }
            .frame(width: Self.nameColumn, alignment: .leading)
            // The bar is a share of its full-width track, so 100 % fills the track.
            GeometryReader { geo in
                Capsule()
                    .fill(LinearGradient(colors: [Theme.signal.opacity(0.5), Theme.signal],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: grown ? max(geo.size.height, geo.size.width * share) : geo.size.height)
            }
            .frame(height: Theme.shareBar)
            .background(Theme.track, in: Capsule())
            Text(words == 1 ? "1 word" : "\(words.formatted()) words")
                .font(.hkCaption.monospacedDigit())
                .foregroundStyle(Theme.ink2)
                .frame(width: Self.wordsColumn, alignment: .trailing)
            Text(share.formatted(.percent.precision(.fractionLength(0))))
                .font(.hkDisplayS)
                .foregroundStyle(Theme.ink)
                .frame(width: Self.shareColumn, alignment: .trailing)
        }
        .lineLimit(1)
        .frame(minHeight: Theme.iconTile)
        .onAppear {
            withAnimation(Theme.reducesMotion ? Theme.calm
                          : .spring(response: 0.9, dampingFraction: 0.86).delay(0.2 + 0.05 * Double(order))) { grown = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(category.rawValue): \(words) words, \(Int((share * 100).rounded())) percent")
    }
}

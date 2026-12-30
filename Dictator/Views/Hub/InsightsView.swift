import SwiftUI

/// Lifetime numbers from the local usage ledger: how much, on which days, how fast, and where. Counts only; everything stays on this Mac.
struct InsightsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window
    @State private var confirmReset = false

    private var ledger: UsageLedger { model.usageLedger }

    var body: some View {
        HubPage(.insights) {
            headline
        } content: {
            SheetScroll {
                yearSection.reveal(1)
                figures.reveal(2)
                categories.reveal(3)
                VoiceProfileSection(profile: VoiceProfile(entries: model.dictationHistory, ledger: ledger),
                                    savesHistory: model.savesDictationHistory)
                    .reveal(4)
                if ledger.totalDictations > 0 {
                    Button("Reset insights…") { confirmReset = true }
                        .buttonStyle(SecondaryButtonStyle())
                        .confirmationDialog("Reset insights?", isPresented: $confirmReset) {
                            Button("Reset", role: .destructive) { model.resetUsageInsights() }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("Clears these totals and your streak. History is not changed.")
                        }
                }
            }
        }
    }

    // MARK: Headline

    /// The number itself is the page's title.
    private var headline: some View {
        StageHeader(subtitle: summaryLine) {
            Group {
                if ledger.totalWords == 0 {
                    Text("Not a word yet.")
                } else {
                    // Short of room, the figure stays and the sentence around it goes.
                    ViewThatFits(in: .horizontal) {
                        count(before: "You’ve said")
                        count(before: nil)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ledger.totalWords == 0 ? "Insights. Not a word yet."
                                : "Insights. You’ve said \(ledger.totalWords.formatted()) words.")
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("page.header")
        } actions: {
            if ledger.totalWords > 0 { standing }
        }
    }

    private func count(before: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.headline * 0.24) {
            if let before { Text(before) }
            CountingNumber(value: ledger.totalWords, delay: 0.15)
            Text(ledger.totalWords == 1 ? "word." : "words.")
        }
        .fixedSize()
    }

    /// Your rank, and how far the next one is.
    private var standing: some View {
        VStack(alignment: .trailing, spacing: Theme.s1) {
            Text(SpeakerRank.current(words: ledger.totalWords).title)
                .font(.hkFigureM)
                .tracking(-0.6)
            Text(SpeakerRank.progress(words: ledger.totalWords))
                .foregroundStyle(Theme.stageInk2)
            if let monthLine {
                Text(monthLine).foregroundStyle(Theme.stageInk2)
            }
        }
        .font(.hkCaption)
        .lineLimit(1)
        .multilineTextAlignment(.trailing)
        .fixedSize()
        // This corner sits on the brightest silk, so the words get a soft patch of the stage behind them.
        .background {
            EllipticalGradient(stops: [.init(color: Theme.stageLow.opacity(0.85), location: 0),
                                       .init(color: Theme.stageLow.opacity(0.7), location: 0.6),
                                       .init(color: Theme.stageLow.opacity(0), location: 1)])
                .padding(.horizontal, -Theme.s7)
                .padding(.vertical, -Theme.s5)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
    }

    /// "Up 24% this month".
    private var monthLine: String? {
        guard let change = ledger.monthChange() else { return nil }
        let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
        return "\(change >= 0 ? "Up" : "Down") \(percent) this month"
    }

    private var summaryLine: String {
        guard ledger.totalWords > 0 else {
            return model.savesDictationHistory
                ? "Hold your shortcut and talk. Your words add up here, on this Mac."
                : "Insights are recorded only while saving history is on, in Settings › Data & privacy."
        }
        guard let saved = VoiceProfile.timeSavedFigure(minutes: VoiceProfile.minutesSaved(ledger: ledger)) else {
            return bookComparison
        }
        // The line has to fit beside your rank, so a narrow window keeps the part about you.
        guard window.width >= Theme.narrowWindow else { return "You’ve saved \(saved) of typing." }
        return bookComparison + " You’ve saved \(saved) of typing."
    }

    private var bookComparison: String {
        let words = ledger.totalWords
        let books = Double(words) / Double(UsageLedger.wordsPerBook)
        if books >= 1 {
            let figure = books.formatted(.number.precision(.fractionLength(0...1)))
            return figure == "1" ? "That’s about a novel’s worth." : "That’s about \(figure) novels’ worth."
        }
        let pages = words / 300
        return pages >= 1 ? "That’s about \(pages) page\(pages == 1 ? "" : "s") of a novel." : "Your first page is on its way."
    }

    // MARK: Year

    private var yearSection: some View {
        VoiceYearChart(year: VoiceYear(words: ledger.dailyWords()))
    }

    // MARK: Figures

    /// Four figures in a row, split by hairlines; two by two in a narrow window.
    private var figures: some View {
        let wpm = ledger.wordsPerMinute ?? 0
        let ratio = Double(wpm) / Double(UsageLedger.typingWordsPerMinute)
        let count = ledger.totalDictations
        let longest = ledger.longestStreak()
        let all = [
            Figure(value: wpm == 0 ? "–" : wpm.formatted(), label: "words a minute",
                   detail: wpm == 0 ? "Not measured yet"
                       : ratio.formatted(.number.precision(.fractionLength(1))) + " times typing speed",
                   help: "Compared with typing at about \(UsageLedger.typingWordsPerMinute) words per minute"),
            Figure(value: count.formatted(), label: count == 1 ? "dictation" : "dictations",
                   detail: count == 0 ? "None yet" : "About \((ledger.totalWords / count).formatted()) words each"),
            Figure(value: ledger.wordsCleaned.formatted(), label: "words struck", detail: "Fillers and corrections",
                   help: "Fillers, spoken corrections and your rules, fixed on this Mac."),
            Figure(value: ledger.currentStreak().formatted(),
                   label: ledger.currentStreak() == 1 ? "day in a row" : "days in a row",
                   detail: longest == 0 ? "Starts with your first" : "Your longest is \(longest)"),
        ]
        let rows = window.width < Theme.narrowWindow ? [Array(all[0..<2]), Array(all[2..<4])] : [all]
        return VStack(spacing: Theme.s5) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(alignment: .top, spacing: Theme.s5) {
                    ForEach(rows[row].indices, id: \.self) { index in
                        if index > 0 { ColumnRule() }
                        FigureView(figure: rows[row][index])
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, Theme.s5)
        .overlay(alignment: .top) { RowDivider() }
    }

    // MARK: Where

    private var categories: some View {
        let categories = ledger.categories
        return VStack(alignment: .leading, spacing: Theme.s4) {
            SectionTitle("Where you hold court")
            if categories.isEmpty {
                Text("The apps you dictate in show up here after your first dictation.")
                    .font(.hkCallout).foregroundStyle(Theme.ink2)
            } else {
                ShareBar(shares: categories.map { .init(category: $0.category, words: $0.words, share: $0.share) })
            }
        }
        .padding(.top, Theme.s5)
        .overlay(alignment: .top) { RowDivider() }
    }
}

/// A figure in a row of them: the number, what it counts, and one line that puts it in proportion.
private struct Figure {
    var value: String
    var label: String
    var detail: String
    var help = ""
}

private struct FigureView: View {
    var figure: Figure

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(figure.value)
                .font(.hkFigureXL)
                .tracking(-1.5)
                .contentTransition(.numericText())
                .minimumScaleFactor(0.6)
            Text(figure.label)
                .font(.hkCallout.weight(.medium))
                .padding(.top, Theme.s2)
            Text(figure.detail)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink3)
                .minimumScaleFactor(0.85)
                .padding(.top, Theme.s0)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(figure.help)
        .accessibilityElement(children: .combine)
    }
}

/// The year as one voice. Point at a day to read it.
private struct VoiceYearChart: View {
    var year: VoiceYear
    @State private var pointed: Int?

    private static let caption = "One line is one day. The longer it is, the more you said."
    /// Bars stop growing here, so a short history doesn't turn into columns.
    private static let thickest: CGFloat = 4

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            SectionTitle(year.isWholeYear ? "Your year, out loud" : "Your days, out loud") {
                Text(pointed.map(reading) ?? Self.caption)
                    .font(.hkCaption.monospacedDigit())
                    .foregroundStyle(pointed == nil ? Theme.ink3 : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
            }
            GeometryReader { geo in
                let pitch = geo.size.width / CGFloat(max(1, year.days.count))
                VStack(alignment: .leading, spacing: Theme.s2) {
                    bars(pitch: pitch)
                    ZStack(alignment: .topLeading) {
                        ForEach(year.months, id: \.index) { month in
                            Text(month.name)
                                .font(.hkMeta)
                                .foregroundStyle(Theme.ink3)
                                .fixedSize()
                                .offset(x: CGFloat(month.index) * pitch)
                        }
                    }
                    .frame(height: Theme.iconM, alignment: .topLeading)
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point):
                        let index = Int(point.x / pitch)
                        pointed = year.days.indices.contains(index) ? index : nil
                    case .ended: pointed = nil
                    }
                }
            }
            .frame(height: Theme.yearHeight)
        }
        // One sentence instead of a stop for every day of the year.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Words dictated each day over the last \(year.days.count) days")
        .accessibilityValue("You dictated on \(year.spokenDays) of them")
    }

    private func bars(pitch: CGFloat) -> some View {
        Canvas { context, size in
            let width = min(Self.thickest, max(1, pitch * 0.62))
            for (index, day) in year.days.enumerated() {
                let half = max(Theme.hairlineWidth, size.height / 2 * day.level)
                let bar = CGRect(x: (CGFloat(index) + 0.5) * pitch - width / 2, y: size.height / 2 - half,
                                 width: width, height: half * 2)
                let color: Color = pointed == index ? Theme.ink
                    : day.words == 0 ? Theme.ink3.opacity(0.4) : Theme.signal.opacity(0.5 + 0.5 * day.level)
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2), with: .color(color))
            }
        }
        .mask(alignment: .leading) { Unrolling() }
    }

    private func reading(_ index: Int) -> String {
        guard year.days.indices.contains(index) else { return Self.caption }
        let day = year.days[index]
        let date = day.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return day.words == 0 ? "\(date): not a word" : "\(date): \(day.words.formatted()) word\(day.words == 1 ? "" : "s")"
    }
}

/// Uncovers what it masks from left to right, once, as it appears.
private struct Unrolling: View {
    @State private var isOpen = Theme.reducesMotion

    var body: some View {
        Rectangle()
            .scaleEffect(x: isOpen ? 1 : 0, anchor: .leading)
            .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.15)) { isOpen = true } }
    }
}

/// Your words split by the kind of app they went into: one bar, most first, and its key below.
private struct ShareBar: View {
    struct Share: Identifiable {
        var category: UsageCategory
        var words: Int
        var share: Double
        var id: String { category.rawValue }
    }

    var shares: [Share]
    private static let gap: CGFloat = 2
    /// The narrowest slice that can still be seen.
    private static let least: CGFloat = 4

    /// The accent, a step lighter for each kind after the first.
    private static func strength(_ rank: Int) -> Double { [1, 0.7, 0.48, 0.32, 0.2][min(rank, 4)] }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            GeometryReader { geo in
                let room = max(0, geo.size.width - Self.gap * CGFloat(shares.count - 1) - Self.least * CGFloat(shares.count))
                HStack(spacing: Self.gap) {
                    ForEach(Array(shares.enumerated()), id: \.element.id) { rank, item in
                        Rectangle()
                            .fill(Theme.signal.opacity(Self.strength(rank)))
                            .frame(width: Self.least + room * item.share)
                            .help("\(item.category.rawValue): \(item.words.formatted()) words")
                    }
                }
            }
            .frame(height: Theme.shareBar)
            .clipShape(RoundedRectangle(cornerRadius: Theme.figureGap, style: .continuous))
            .mask(alignment: .leading) { Unrolling() }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Theme.recordColumn), alignment: .topLeading)],
                      alignment: .leading, spacing: Theme.s4) {
                ForEach(Array(shares.enumerated()), id: \.element.id) { rank, item in
                    HStack(alignment: .firstTextBaseline, spacing: Theme.s2) {
                        RoundedRectangle(cornerRadius: Theme.s0, style: .continuous)
                            .fill(Theme.signal.opacity(Self.strength(rank)))
                            .frame(width: Theme.iconXS, height: Theme.iconXS)
                        VStack(alignment: .leading, spacing: Theme.s0) {
                            Text("\(item.category.rawValue) \(item.share.formatted(.percent.precision(.fractionLength(0))))")
                                .font(.hkCallout.weight(.medium))
                            Text(item.words == 1 ? "1 word" : "\(item.words.formatted()) words")
                                .font(.hkCaption.monospacedDigit())
                                .foregroundStyle(Theme.ink3)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.category.rawValue): \(item.words) words, \(Int((item.share * 100).rounded())) percent")
                }
            }
            if shares.contains(where: { $0.category == .other }) {
                Text("Older dictations, from before Insights, count as Other.")
                    .font(.hkCaption).foregroundStyle(Theme.ink3)
            }
        }
    }
}

/// "Your voice": traits that unlock one at a time, with an honest count before the first.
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
                if profile.historyCount > 0 {
                    Text("Read from your last \(profile.historyCount) saved dictation\(profile.historyCount == 1 ? "" : "s") on this Mac.")
                        .font(.hkCaption).foregroundStyle(Theme.ink2)
                } else {
                    Text("History saving is currently off. Turn it on in Settings › Data & privacy to refresh your voice profile.")
                        .font(.hkCaption).foregroundStyle(Theme.ink2)
                }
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
                         detail: "A phrase shows here once it’s in \(VoiceProfile.minimumPhraseDictations) dictations.")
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

/// A trait on the page: a hairline over it, and room.
private struct InsightCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.stackGap) { content }
            .padding(.vertical, Theme.s4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .overlay(alignment: .top) { RowDivider() }
    }
}

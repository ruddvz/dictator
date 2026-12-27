import SwiftUI

/// The Style page's stage: one sentence with its slips, and what Dictator makes of it at the
/// chosen level. The words cleanup drops are struck out where they stand, so the choice shows
/// what it does instead of describing it.
struct CleanupStage: View {
    var level: CleanupLevel
    var hasAI: Bool

    private var result: String { level.sampleAfter(hasAI: hasAI) }
    private var words: [CleanupPreview.Word] { CleanupPreview.words(raw: level.sampleBefore, cleaned: result) }

    private var verdict: String {
        let struck = words.filter(\.removed).count
        return struck == 0 ? "Word for word, as you said it." : "\(struck) words struck from the record."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StageStatus(text: "You say", isLit: false)
            words.reduce(Text("")) { line, word in
                line + Text(word.text)
                    .foregroundStyle(word.removed ? Theme.stageInk2 : Theme.stageInk)
                    .strikethrough(word.removed, color: Theme.heroGlow)
                + Text(" ")
            }
            .font(.hkBody)
            .lineSpacing(Theme.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Theme.s2)
            Spacer(minLength: Theme.s5)
            StageStatus(text: "Dictator types")
            Text(result)
                .font(.hkTitle1)
                .tracking(-0.6)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.s2)
            Text(verdict)
                .font(.hkCaption)
                .foregroundStyle(Theme.stageInk2)
                .padding(.top, Theme.s2)
        }
        .id(level)
        .transition(.opacity)
        .padding(.horizontal, Theme.stagePadding)
        .padding(.vertical, Theme.s5 + Theme.s1)
        .frame(maxWidth: .infinity, minHeight: Theme.fileStageHeight, alignment: .leading)
        .stage { SilkView(pattern: .home) }
        .animation(Theme.gentle, value: level)
        .accessibilityElement(children: .combine)
    }
}

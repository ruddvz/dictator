import SwiftUI

/// Style's proof: one sentence as you'd say it, marked up the way Dictator edits it at the chosen
/// level. What it drops is struck where it stands, so the choice shows what it does.
struct CleanupProof: View {
    var level: CleanupLevel
    var hasAI: Bool
    /// What holds at every level, said under the verdict.
    var note: String

    private var edits: [CleanupPreview.Edit] {
        CleanupPreview.edits(raw: level.sampleBefore, cleaned: level.sampleAfter(hasAI: hasAI))
    }

    private var verdict: String {
        let struck = edits.filter { $0.kind == .struck }.count
        return struck == 0 ? "Word for word, as you said it."
            : "\(struck) word\(struck == 1 ? "" : "s") struck from the record."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            Text(level == .raw ? "You say, Dictator writes" : "You say, Dictator strikes")
                .font(.hkCaption.weight(.medium))
                .foregroundStyle(Theme.signal)
            edits.reduce(Text("")) { line, edit in
                line + Text(edit.text)
                    .foregroundStyle(edit.kind == .struck ? Theme.ink3 : edit.kind == .added ? Theme.signal : Theme.ink)
                    .strikethrough(edit.kind == .struck, color: Theme.signal)
                + Text(" ")
            }
            .font(.hkProof)
            .tracking(-1)
            .lineSpacing(Theme.readingLeading)
            .fixedSize(horizontal: false, vertical: true)
            .id(level)
            .transition(.opacity)
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text(verdict)
                    .foregroundStyle(Theme.ink2)
                    .contentTransition(.opacity)
                Text(note)
                    .foregroundStyle(Theme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.hkCaption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Theme.gentle, value: level)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("You say: \(level.sampleBefore) Dictator types: \(level.sampleAfter(hasAI: hasAI)) \(note)")
    }
}

/// How strictly your words are edited, as three stops down one line, least first.
struct CleanupTrack: View {
    var level: CleanupLevel
    var isPolishAvailable: Bool
    var choose: (CleanupLevel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(CleanupLevel.allCases) { item in
                CleanupStop(level: item, isSelected: item == level, isFirst: item == CleanupLevel.allCases.first,
                            isLast: item == CleanupLevel.allCases.last,
                            isPassed: (CleanupLevel.allCases.firstIndex(of: item) ?? 0)
                                < (CleanupLevel.allCases.firstIndex(of: level) ?? 0)) { choose(item) }
                    // Polished needs Apple Intelligence or the local model; without either it can't be chosen.
                    .disabled(item == .polished && !isPolishAvailable)
                    .help(item == .polished && !isPolishAvailable
                          ? "Download the on-device cleanup model below, or turn on Apple Intelligence" : "")
            }
        }
        .animation(Theme.snappy, value: level)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Cleanup level")
    }
}

private struct CleanupStop: View {
    @Environment(\.isEnabled) private var isEnabled
    var level: CleanupLevel
    var isSelected: Bool
    var isFirst: Bool
    var isLast: Bool
    /// The choice is further down, and this stop's work is done on the way.
    var isPassed: Bool
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.s4 + Theme.s1) {
                ZStack {
                    Circle().fill(Theme.sheet)
                    Circle().strokeBorder(isSelected || isPassed ? Theme.signal : hovering ? Theme.ink3 : Theme.keycapEdge,
                                          lineWidth: Theme.selectedStroke)
                    Circle().fill(Theme.signal).padding(Theme.s1)
                        .scaleEffect(isSelected ? 1 : 0.2)
                        .opacity(isSelected ? 1 : 0)
                }
                .frame(width: Theme.iconL, height: Theme.iconL)
                .padding(.top, Theme.s1)
                VStack(alignment: .leading, spacing: Theme.s1) {
                    Text(level.rawValue).font(.hkTitle2)
                    Text(level.detail)
                        .font(.hkCaption)
                        .foregroundStyle(Theme.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, isLast ? 0 : Theme.s5)
            .background(alignment: .topLeading) {
                if !isLast {
                    Rectangle()
                        .fill(isPassed ? Theme.signal : Theme.hairline)
                        .frame(width: Theme.ruleWidth)
                        .padding(.top, Theme.s1 + Theme.iconL)
                        .padding(.bottom, -Theme.s1)
                        .offset(x: (Theme.iconL - Theme.ruleWidth) / 2)
                }
            }
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 && isEnabled }
        .animation(Theme.fade, value: hovering)
        .accessibilityLabel("\(level.rawValue). \(level.detail)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

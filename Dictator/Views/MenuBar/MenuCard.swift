import AppKit
import SwiftUI

/// The card at the top of the menu: a small stage with the mark, what Dictator is doing or how to
/// start, and today's words. It takes the width the menu gives it, so it reaches both edges
/// whatever the rows below need.
struct MenuCard: View {
    struct Content: Equatable {
        var state: MenuBarState
        var title: String
        var detail: String
        /// Words dictated today.
        var words: Int

        var spoken: String {
            [title, detail, words > 0 ? "\(words.formatted()) \(words == 1 ? "word" : "words") today" : nil]
                .compactMap { $0 }.joined(separator: " ")
        }
    }

    var content: Content
    /// Under the pointer: a click opens the window.
    var isHighlighted = false

    static let height: CGFloat = 76
    /// Room for the longest line beside today's words. A menu with wider rows is wider, and the card with it.
    static let minWidth: CGFloat = 288

    @MainActor private static let silk = SilkPattern.home.still(size: CGSize(width: 400, height: height), scale: 2)

    var body: some View {
        HStack(spacing: Theme.s3) {
            DictatorMark(height: Theme.iconXL, live: content.state == .listening || content.state == .meeting,
                         cursor: Theme.creamHigh, voice: content.state == .attention ? Theme.stageAlert : Theme.heroGlow)
            VStack(alignment: .leading, spacing: Theme.s0) {
                Text(content.title).font(.hkDisplayS).tracking(-0.2)
                Text(content.detail).font(.hkMeta).foregroundStyle(Theme.stageInk2)
            }
            Spacer(minLength: 0)
            if content.words > 0 {
                VStack(alignment: .trailing, spacing: Theme.s0) {
                    Text(content.words.formatted()).font(.hkDisplayS)
                    Text("today").font(.hkMeta).foregroundStyle(Theme.stageInk2)
                }
                .fixedSize()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(Theme.stageInk)
        .padding(.horizontal, Theme.s4)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .background {
            ZStack {
                LinearGradient(colors: [Theme.stageHigh, Theme.stageMid, Theme.stageLow],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                if let silk = Self.silk {
                    // Kept to the right, clear of the title.
                    Image(nsImage: silk).resizable().opacity(0.45)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: .black, location: 0.8)],
                                             startPoint: .leading, endPoint: .trailing))
                }
                Theme.stageInk.opacity(isHighlighted ? 0.08 : 0)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Theme.stageEdgeLit, Theme.stageEdge], startPoint: .top, endPoint: .bottom),
                          lineWidth: Theme.hairlineWidth))
        .environment(\.colorScheme, .dark)
    }
}

/// The card's place in the menu: the menu stretches it to its own width, and the margins are the
/// same on both sides.
final class MenuCardView: NSView {
    var content: MenuCard.Content { didSet { if content != oldValue { update() } } }
    var isHighlighted = false { didSet { if isHighlighted != oldValue { update() } } }

    /// The sides, and the space above and below. The menu adds a little of its own at the top.
    static let margin = NSSize(width: Theme.s2, height: Theme.s1)

    private let host: NSHostingView<MenuCard>
    private let open: @MainActor () -> Void

    init(content: MenuCard.Content, open: @escaping @MainActor () -> Void) {
        self.content = content
        self.open = open
        host = NSHostingView(rootView: MenuCard(content: content))
        super.init(frame: NSRect(x: 0, y: 0, width: MenuCard.minWidth + 2 * Self.margin.width,
                                 height: MenuCard.height + 2 * Self.margin.height))
        autoresizingMask = [.width]
        // Not the menu's see-through material: the stage keeps its own colours.
        appearance = NSAppearance(named: .darkAqua)
        host.sizingOptions = []
        host.frame = bounds.insetBy(dx: Self.margin.width, dy: Self.margin.height)
        host.autoresizingMask = [.width]
        addSubview(host)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(content.spoken)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func update() {
        host.rootView = MenuCard(content: content, isHighlighted: isHighlighted)
        setAccessibilityLabel(content.spoken)
    }

    override var allowsVibrancy: Bool { false }

    /// The whole card is one button.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func mouseUp(with event: NSEvent) { choose() }

    override func accessibilityPerformPress() -> Bool {
        choose()
        return true
    }

    /// The menu closes first, so the window opens in front of nothing.
    private func choose() {
        enclosingMenuItem?.menu?.cancelTracking()
        let open = open
        DispatchQueue.main.async { open() }
    }
}

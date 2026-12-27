import AppKit
import SwiftUI

/// The card at the top of the menu: a small stage with the mark, what Dictator is doing or how to
/// start, and today's words. The menu itself stays a real macOS menu, so arrow keys, VoiceOver and
/// submenus work, and the app you are typing in keeps its cursor. A menu item can only hold a
/// picture, so the card is drawn once per change and handed over as one.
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
    var silk: NSImage?

    static let size = CGSize(width: 296, height: 76)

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
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            ZStack {
                LinearGradient(colors: [Theme.stageHigh, Theme.stageMid, Theme.stageLow],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                if let silk {
                    // Kept to the right, clear of the title.
                    Image(nsImage: silk).resizable().opacity(0.45)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: .black, location: 0.8)],
                                             startPoint: .leading, endPoint: .trailing))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Theme.stageEdgeLit, Theme.stageEdge], startPoint: .top, endPoint: .bottom),
                          lineWidth: Theme.hairlineWidth))
        .environment(\.colorScheme, .dark)
    }

    // MARK: Showing it

    /// macOS 27 hides menu item pictures unless the item asks to keep its own, which left the card
    /// blank. SwiftUI has no way to ask at full size, so the item is asked as the menu opens.
    @MainActor static func keepVisible(in menu: NSMenu) {
        // The property arrived with the macOS 27 SDK; older Xcodes must still build.
        #if compiler(>=6.4)
        if #available(macOS 27.0, *) {
            for item in menu.items where item.image?.size == size {
                item.preferredImageVisibility = .visible
            }
        }
        #endif
    }

    // MARK: Picture

    @MainActor private static let silkImage = SilkPattern.home.still(size: size, scale: 2)
    @MainActor private static var last: (content: Content, image: NSImage)?

    /// The card as a picture, drawn again only when what it says changes.
    @MainActor
    static func image(_ content: Content) -> NSImage? {
        if let last, last.content == content { return last.image }
        let renderer = ImageRenderer(content: MenuCard(content: content, silk: silkImage))
        renderer.scale = 2
        guard let image = renderer.nsImage else { return nil }
        image.accessibilityDescription = content.spoken
        last = (content, image)
        return image
    }
}

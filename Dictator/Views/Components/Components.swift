import SwiftUI

/// The one page header: serif title, optional subtitle (or a custom `detail` line), and
/// trailing actions centred on the title line. It owns the gap to the first section, so every
/// page's content starts the same distance below its title.
struct PageHeader<Detail: View, Actions: View>: View {
    var eyebrow: String = ""
    var title: String
    var subtitle: String = ""
    @ViewBuilder var detail: Detail
    @ViewBuilder var actions: Actions

    var body: some View {
        // Trailing actions line up with the title line, not the middle of title + subtitle.
        HStack(alignment: .pageTitle, spacing: Theme.s4) {
            VStack(alignment: .leading, spacing: Theme.titleGap) {
                // Only lab steps carry a visible eyebrow; elsewhere the sidebar already says where you are.
                if eyebrow.hasPrefix("Step") {
                    SectionLabel(title: eyebrow)
                }
                // The silk behind the title (`PageWash`) is the page's signature, so the title
                // itself stands alone.
                Text(title)
                    .font(.hkPageTitle)
                    .tracking(-1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("page.header")
                    .alignmentGuide(.pageTitle) { $0[VerticalAlignment.center] }
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.hkCallout)
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(2)
                        .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                detail
            }
            Spacer(minLength: Theme.s4)
            HStack(spacing: Theme.controlGap) { actions }
                .alignmentGuide(.pageTitle) { $0[VerticalAlignment.center] }
        }
        // `PageColumn` spaces sections by `sectionGap`; the header adds the rest of `headerGap`.
        .padding(.bottom, Theme.headerGap - Theme.sectionGap)
        .reveal(0)
    }
}

extension VerticalAlignment {
    /// The centre of a `PageHeader`'s title line.
    private enum PageTitle: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }
    static let pageTitle = VerticalAlignment(PageTitle.self)
}

extension PageHeader where Detail == EmptyView {
    init(eyebrow: String = "", title: String, subtitle: String = "", @ViewBuilder actions: () -> Actions) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, detail: { EmptyView() }, actions: actions)
    }
}

extension PageHeader where Detail == EmptyView, Actions == EmptyView {
    init(eyebrow: String = "", title: String, subtitle: String = "") {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, detail: { EmptyView() }, actions: { EmptyView() })
    }
}

extension View {
    /// The one page layout: a column up to `maxWidth`, `pageTop` below the top of the sheet and
    /// `pageGutter` from its sides. Every page shares the same left edge and maximum width.
    /// The silk sits behind the title and scrolls away with it, except on a page that opens with
    /// a stage, which brings its own.
    func pageLayout(maxWidth: CGFloat = Theme.pageWidth) -> some View {
        frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: Theme.homeWidth, alignment: .leading)
            .padding(.horizontal, Theme.pageGutter)
            .padding(.top, Theme.pageTop)
            .padding(.bottom, Theme.pageBottom)
            .frame(maxWidth: .infinity, alignment: .top)
            .background(alignment: .top) {
                PageWash()
            }
    }
}

/// A hub page's column: a `PageHeader` first, then sections `sectionGap` apart, laid out by
/// `pageLayout`. Pages use this instead of their own stack so gaps can't drift.
struct PageColumn<Content: View>: View {
    var maxWidth: CGFloat = Theme.pageWidth
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.sectionGap) { content }
            .pageLayout(maxWidth: maxWidth)
    }
}

/// The one in-page section heading: a serif title, an optional one-line subtitle, and an
/// optional trailing accessory (a count, a search field, an icon button) on the title line.
struct SectionTitle<Trailing: View>: View {
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            HStack(alignment: .center, spacing: Theme.controlGap) {
                Text(title)
                    .font(.hkDisplayBand)
                    .tracking(-0.35)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Theme.s4)
                trailing
            }
            // Accessories are at most a field tall, so a title row is the same height on every page.
            .frame(minHeight: Theme.fieldHeight)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.hkCallout)
                    .foregroundStyle(Theme.ink2)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension SectionTitle where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// A titled section on a page: `SectionTitle`, then its content `sectionTitleGap` below and
/// `stackGap` apart.
struct PageSection<Trailing: View, Content: View>: View {
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    init(_ title: String, subtitle: String? = nil,
         @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.sectionTitleGap) {
            SectionTitle(title, subtitle: subtitle) { trailing }.findable(title)
            VStack(alignment: .leading, spacing: Theme.stackGap) { content }
        }
    }
}

extension PageSection where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title, subtitle: subtitle, trailing: { EmptyView() }, content: content)
    }
}

// MARK: - Selectable cards

/// Grid whose rows take the height of their tallest card, with `gridGap` gutters both ways.
struct CardGrid<Item: Identifiable, Cell: View>: View {
    var items: [Item]
    var columns = 3
    @ViewBuilder var cell: (Item) -> Cell

    var body: some View {
        let rows = stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }
        Grid(alignment: .topLeading, horizontalSpacing: Theme.gridGap, verticalSpacing: Theme.gridGap) {
            ForEach(rows.indices, id: \.self) { index in
                GridRow {
                    ForEach(rows[index]) { item in
                        cell(item).frame(maxHeight: .infinity, alignment: .top)
                    }
                    // Short last rows keep full-width columns.
                    ForEach(0..<(columns - rows[index].count), id: \.self) { _ in
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    }
                }
            }
        }
    }
}

/// One choice among cards (Style's cleanup and tone cards, Transforms' tiles): an optional
/// glyph, a serif title with a check when chosen, a short description, then optional content
/// pinned to the bottom. Same padding, minimum height and selected treatment everywhere.
struct SelectableCard<Footer: View>: View {
    var title: String
    var detail: String
    var symbol: String? = nil
    var isSelected: Bool
    var minHeight: CGFloat = Theme.optionCardHeight
    var detailLines: Int? = nil
    var action: () -> Void
    @ViewBuilder var footer: Footer
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.stackGap) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.iconGap) {
                    if let symbol {
                        SymbolGlyph(symbol, size: Theme.iconL)
                            .hushIconActive(isSelected)
                            .hushIconHover(hovering)
                            .foregroundStyle(isSelected || hovering ? Theme.signal : Theme.ink2)
                            .frame(width: Theme.iconColumn)
                    }
                    Text(title)
                        .font(.hkCardTitle)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Glyph(.checkCircle, size: Theme.iconL, active: true)
                        .symbolRenderingMode(.monochrome)
                        .foregroundStyle(Theme.signal)
                        .opacity(isSelected ? 1 : 0)
                        .scaleEffect(isSelected ? 1 : 0.6)
                        .accessibilityHidden(true)
                }
                Text(detail)
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(detailLines)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                footer
            }
            .padding(Theme.cardPadding)
            .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)
            .background { LiftedShape(fill: isSelected ? Theme.signalSoft : Theme.card) }
            .overlay(RoundedRectangle(cornerRadius: Theme.r2, style: .continuous)
                .strokeBorder(isSelected ? Theme.signal : hovering ? Theme.signalEdge : .clear,
                              lineWidth: isSelected ? Theme.selectedStroke : Theme.hairlineWidth))
            .contentShape(RoundedRectangle(cornerRadius: Theme.r2, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(Theme.snappy, value: hovering)
        .animation(Theme.snappy, value: isSelected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension SelectableCard where Footer == EmptyView {
    init(title: String, detail: String, symbol: String? = nil, isSelected: Bool,
         minHeight: CGFloat = Theme.optionCardHeight, detailLines: Int? = nil, action: @escaping () -> Void) {
        self.init(title: title, detail: detail, symbol: symbol, isSelected: isSelected,
                  minHeight: minHeight, detailLines: detailLines, action: action) { EmptyView() }
    }
}

/// Gives any remaining GroupBox the same filled card as a settings group.
struct CardGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Theme.s3) {
            configuration.label
                .font(.hkTitle3)
                .foregroundStyle(Theme.ink)
                .labelStyle(.titleOnly)
            configuration.content
                .font(.hkBody)
        }
        .card(padding: Theme.cardPadding)
    }
}

// MARK: - Rows (Wispr-style: one-line label, short description, right-aligned control)

/// A titled stack of rows, straight on the paper. Rows draw a hairline above themselves; the
/// first one is masked away, so dividers only ever sit between rows.
struct SettingsGroup<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s1) {
            if let title {
                SectionTitle(title).findable(title)
            }
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .withoutFirstDivider()
            if let footer {
                Text(footer)
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .reveal(1)
    }
}

extension EnvironmentValues {
    /// The setting a search just opened, by its title.
    @Entry var foundSetting: String? = nil
}

extension View {
    /// A place search can land on: the page scrolls to it and it lights up for a moment.
    func findable(_ title: String) -> some View { modifier(Findable(title: title)) }
}

private struct Findable: ViewModifier {
    @Environment(\.foundSetting) private var found
    var title: String

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .fill(Theme.signalSoft)
                    .padding(.horizontal, -Theme.rowPaddingH)
                    .opacity(found == title ? 1 : 0)
                    .animation(Theme.gentle, value: found == title)
            }
            .id(title)
    }
}

private extension View {
    /// Masks the hairline above the first row, leaving the hover fills room at the sides.
    func withoutFirstDivider() -> some View {
        mask { Rectangle().padding(.top, Theme.hairlineWidth).padding(.horizontal, -Theme.pageGutter) }
    }
}

/// Hairline that separates rows inside a `SettingsGroup` or `ListGroup`.
struct RowDivider: View {
    var body: some View {
        Rectangle().fill(Theme.hairline).frame(height: Theme.hairlineWidth)
    }
}

/// Label, optional short description, and a right-aligned control. The description always shows
/// in full: it can carry the one thing to do next, so it wraps rather than being cut off.
struct SettingsRow<Control: View>: View {
    var title: String
    var detail: String? = nil
    var detailTint: Color = Theme.ink2
    @ViewBuilder var control: Control

    var body: some View {
        HStack(alignment: .center, spacing: Theme.s4) {
            VStack(alignment: .leading, spacing: Theme.s1) {
                Text(title)
                    .font(.hkRowTitle)
                    .foregroundStyle(Theme.ink)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.hkCallout)
                        .foregroundStyle(detailTint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // One measure for every row's detail, so lines wrap at the same place down a group.
            .frame(maxWidth: Theme.detailWidth, alignment: .leading)
            Spacer(minLength: Theme.s4)
            control
        }
        .padding(.vertical, Theme.rowPaddingV)
        .frame(minHeight: Theme.rowMinHeight)
        .findable(title)
        .overlay(alignment: .top) { RowDivider() }
    }
}

extension SettingsRow where Control == EmptyView {
    init(title: String, detail: String? = nil) {
        self.init(title: title, detail: detail) { EmptyView() }
    }
}

/// A row-shaped slot for content that isn't label + control, such as an inline editor.
struct GroupRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.stackGap) { content }
            .padding(.vertical, Theme.rowPaddingV)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { RowDivider() }
    }
}

/// A list on the paper: 52 pt rows split by hairlines.
struct ListGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .withoutFirstDivider()
            .reveal(1)
    }
}

/// One list row with a hover fill and hover-revealed trailing actions.
struct ListRow<Leading: View, Actions: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Stands at the right edge at rest, where the actions come in: a length, say.
    var note: String? = nil
    @ViewBuilder var leading: Leading
    @ViewBuilder var actions: Actions
    @State private var hovering = false
    @FocusState private var actionsFocused: Bool

    private var showsActions: Bool { hovering || actionsFocused }

    var body: some View {
        HStack(alignment: .center, spacing: Theme.s3) {
            leading
            Spacer(minLength: Theme.s2)
            ZStack(alignment: .trailing) {
                if let note {
                    Text(note)
                        .font(.hkCaption.monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                        .fixedSize()
                        .opacity(showsActions ? 0 : 1)
                }
                HStack(spacing: Theme.s0) { actions }
                    .focused($actionsFocused)
                    .opacity(showsActions ? 1 : 0)
                    .offset(x: showsActions || reduceMotion ? 0 : Theme.s2)
            }
        }
        .padding(.vertical, Theme.s3)
        .frame(minHeight: Theme.listRow)
        .hoverFill(hovering)
        .overlay(alignment: .top) { RowDivider() }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(Theme.snappy, value: showsActions)
    }
}

/// Fixed-width menu for a settings row, styled like a secondary button with a chevron.
struct MenuPicker<Value: Hashable>: View {
    @Binding var selection: Value
    var options: [(value: Value, title: String)]
    var width: CGFloat = Theme.menuWidth
    /// The stage's smoked glass instead of a control lifted off paper.
    var isOnStage = false
    @State private var hovering = false

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                // A toggle gets the system's own checkmark. A checkmark picture in the label
                // is hidden by macOS 27.
                Toggle(option.title, isOn: Binding(get: { option.value == selection },
                                                   set: { _ in selection = option.value }))
            }
        } label: {
            MenuPickerLabel(title: options.first(where: { $0.value == selection })?.title ?? "Choose",
                            width: width, hovering: hovering, isOnStage: isOnStage)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
    }
}

/// The closed look of a `MenuPicker`: title and chevron on a lifted control. Shared by
/// controls that open something else, like the language grid, so every menu looks the same.
struct MenuPickerLabel: View {
    var title: String
    var icon: HushIcon?
    /// Fixed width; nil grows to fit the title, never narrower than a menu.
    var width: CGFloat? = Theme.menuWidth
    var hovering = false
    var isOnStage = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: isOnStage ? Theme.stageControlRadius : Theme.controlRadius,
                                     style: .continuous)
        HStack(spacing: Theme.s2) {
            if let icon {
                Glyph(icon).hushIconSize(Theme.iconM).foregroundStyle(Theme.ink2)
            }
            Text(title)
                .lineLimit(1)
            Spacer(minLength: 0)
            Glyph(.chevronDown)
                .hushIconSize(Theme.iconS)
                .foregroundStyle(Theme.ink2)
        }
        .font(.hkControl)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.s3)
        .frame(width: width, height: isOnStage ? Theme.stageButton : Theme.controlHeight)
        .frame(minWidth: width == nil ? Theme.menuWidth : nil)
        .background {
            if isOnStage {
                shape.fill(hovering ? Theme.stageGhostHover : Theme.stageGhost)
            } else {
                LiftedShape(radius: Theme.controlRadius, isControl: true)
            }
        }
        .overlay(shape.strokeBorder(isOnStage ? Theme.stageGhostEdge : hovering ? Theme.fieldEdgeHover : Theme.hairline,
                                    lineWidth: Theme.hairlineWidth))
        .contentShape(Rectangle())
    }
}

/// Sage switch at Wispr's toggle size, for the right side of a settings row.
struct RowToggle: View {
    @Binding var isOn: Bool
    var label: String

    var body: some View {
        Toggle(label, isOn: $isOn)
            .toggleStyle(.switch)
            .labelsHidden()
            .tint(Theme.signal)
            .controlSize(.regular)
    }
}

/// Underlined text tabs (Wispr's "All · Personal · Shared" bar) over a hairline.
struct UnderlineTabs<Value: Hashable>: View {
    @Binding var selection: Value
    var options: [(value: Value, title: String)]
    /// An optional count after each title, in `ink3`; hidden at 0.
    var count: ((Value) -> Int)? = nil
    @Namespace private var underline

    var body: some View {
        HStack(spacing: Theme.s5) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let selected = option.value == selection
                Button {
                    withAnimation(Theme.snappy) { selection = option.value }
                } label: {
                    VStack(spacing: Theme.s2) {
                        HStack(spacing: Theme.s1) {
                            // The semibold title, hidden, reserves the width so selecting a tab doesn't reflow the bar.
                            ZStack {
                                Text(option.title).font(.hkCallout.weight(.semibold)).hidden()
                                Text(option.title)
                                    .font(.hkCallout.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.ink2)
                            }
                            if let count = count?(option.value), count > 0 {
                                Text(count.formatted())
                                    .font(.hkCallout)
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.ink3)
                            }
                        }
                        ZStack {
                            Capsule().fill(.clear).frame(height: Theme.ruleWidth)
                            if selected {
                                Capsule().fill(Theme.ink).frame(height: Theme.ruleWidth)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                    }
                    .fixedSize()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
        .overlay(alignment: .bottom) { RowDivider() }
    }
}

/// A few choices side by side in one sunken track; the chosen one is a lifted key that slides.
struct SegmentedChoice<Value: Hashable>: View {
    @Binding var selection: Value
    var options: [(value: Value, title: String)]
    /// What is being chosen, for VoiceOver.
    var label: String
    @Namespace private var thumb

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let selected = option.value == selection
                Button {
                    withAnimation(Theme.snappy) { selection = option.value }
                } label: {
                    // The medium title, hidden, reserves the width so choosing doesn't reflow the track.
                    ZStack {
                        Text(option.title).font(.hkSubhead.weight(.medium)).hidden()
                        Text(option.title)
                            .font(.hkSubhead.weight(selected ? .medium : .regular))
                            .foregroundStyle(selected ? Theme.ink : Theme.ink2)
                    }
                    .padding(.horizontal, Theme.s3)
                    .frame(height: Theme.toolbarButton)
                    .background {
                        if selected {
                            LiftedShape(radius: Theme.r3, isControl: true)
                                .matchedGeometryEffect(id: "thumb", in: thumb)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .fixedSize()
        .padding(Theme.s1)
        .background(Theme.selection, in: RoundedRectangle(cornerRadius: Theme.controlRadius + Theme.s0, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// One line in a list down the sheet's left side: a transform, a meeting. The open one is tinted.
struct RailRow<Content: View>: View {
    var isSelected: Bool
    var action: () -> Void
    @ViewBuilder var content: (Bool) -> Content
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            content(hovering)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.s3)
                .background(isSelected ? Theme.signalSoft : hovering ? Theme.hover : .clear,
                            in: RoundedRectangle(cornerRadius: Theme.stageControlRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .onHover { hovering = $0 }
        .animation(Theme.fade, value: hovering)
        .animation(Theme.snappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A text box as tall as its text, set straight on the paper, so a page of writing scrolls as one
/// page and not as boxes inside it.
struct GrowingEditor: View {
    @Binding var text: String
    var font: Font = .hkBody
    var lineSpacing: CGFloat = Theme.leading
    var minHeight: CGFloat = Theme.editorShort
    var placeholder = ""
    /// Past this many characters it stops growing and scrolls: about thirty lines.
    var longest = 2_400
    var label: String
    var hint = ""

    private var isLong: Bool { text.utf8.count > longest }
    private var measured: String {
        text.isEmpty ? placeholder + " " : isLong ? String(text.prefix(longest)) : text + "\n"
    }

    var body: some View {
        // Laid out but not read: this is what gives the editor its height.
        Text(measured)
            .font(font)
            .lineSpacing(lineSpacing)
            .foregroundStyle(Theme.ink3)
            .opacity(text.isEmpty ? 1 : 0)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
            .overlay {
                TextEditor(text: $text)
                    .font(font)
                    .lineSpacing(lineSpacing)
                    .scrollContentBackground(.hidden)
                    .scrollDisabled(!isLong)
                    // The editor insets its own text, so it moves out by that much to line up with the page.
                    .padding(.horizontal, -Theme.textEditorInset)
                    .accessibilityLabel(label)
                    .accessibilityHint(hint)
            }
    }
}

/// Centred empty state on the page itself: a quiet glyph, a serif title, one sentence of
/// help and at most one action. No card, no tinted circle.
struct EmptyState<Action: View>: View {
    var icon: HushIcon
    var title: String
    var message: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: Theme.s2) {
            // A silent voice: the ribbon lying flat behind the glyph's tile, waiting for something to say.
            Glyph(icon, size: Theme.iconXL)
                .foregroundStyle(Theme.signal)
                .frame(width: Theme.emptyTile, height: Theme.emptyTile)
                .background { LiftedShape() }
                .background { SilentRibbon().fill(Theme.signalEdge).frame(width: Theme.emptyTile * 4, height: Theme.s5) }
                .padding(.bottom, Theme.s2)
                .accessibilityHidden(true)
            Text(title)
                .font(.hkCardTitle)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.hkCallout)
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: Theme.noteWidth)
                .fixedSize(horizontal: false, vertical: true)
            action.padding(.top, Theme.s2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.s6)
        .reveal()
    }
}

/// The breath ribbon at rest, held still.
private struct SilentRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        BreathRibbon.path(in: rect.size, energy: 0, mode: .rest, time: 0)
            .offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// A secondary Copy button that confirms itself: the glyph turns to a check and the title to
/// "Copied" for `Motion.confirmHold`, then back. The width holds the longer title, so nothing
/// beside it shifts. VoiceOver hears "Copied" announced.
struct CopyButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var title = "Copy"
    var action: () -> Void
    @State private var copied = false
    @State private var token = 0

    var body: some View {
        Button {
            action()
            token += 1
            let current = token
            withAnimation(Theme.snappy) { copied = true }
            AccessibilityNotification.Announcement("Copied").post()
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Motion.confirmHold))
                if current == token { withAnimation(Theme.gentle) { copied = false } }
            }
        } label: {
            ZStack {
                // Reserves the wider of the two titles.
                Label("Copied", icon: .check).hidden()
                Label(title, icon: .copy).hidden()
                Label(copied ? "Copied" : title, icon: copied ? .check : .copy)
                    .contentTransition(.opacity)
                    .id(copied)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityLabel(copied ? "Copied" : title)
    }
}

extension EmptyState where Action == EmptyView {
    init(icon: HushIcon, title: String, message: String) {
        self.init(icon: icon, title: title, message: message) { EmptyView() }
    }
}

/// Multi-channel line plot of motion samples, drawn with Canvas so it keeps up at sensor rate.
struct SignalPlot: View {
    struct Channel {
        var name: String
        var color: Color
        var value: KeyPath<MotionSample, Double>
    }

    var title: String
    var samples: [MotionSample]
    var channels: [Channel]
    /// Visible time span; defaults to the extent of `samples`.
    var span: ClosedRange<TimeInterval>?
    var minScale: Double = 0.02
    var height: CGFloat = 90
    var showsHeader = true

    static let acceleration = [
        Channel(name: "x", color: Theme.signal, value: \.ax),
        Channel(name: "y", color: Theme.finishing, value: \.ay),
        Channel(name: "z", color: Theme.heroMist, value: \.az),
    ]
    static let rotation = [
        Channel(name: "x", color: Theme.signal, value: \.rx),
        Channel(name: "y", color: Theme.finishing, value: \.ry),
        Channel(name: "z", color: Theme.heroMist, value: \.rz),
    ]
    static let attitude = [
        Channel(name: "pitch", color: Theme.signal, value: \.pitch),
        Channel(name: "roll", color: Theme.finishing, value: \.roll),
        Channel(name: "yaw", color: Theme.heroMist, value: \.yaw),
    ]

    var body: some View {
        let range = span ?? ((samples.first?.t ?? 0)...(samples.last?.t ?? 1))
        let visible = samples.filter { range.contains($0.t) }
        let scale = max(minScale, channels.flatMap { c in visible.map { abs($0[keyPath: c.value]) } }.max() ?? 0)

        VStack(alignment: .leading, spacing: Theme.s1) {
            if showsHeader {
                HStack(spacing: Theme.s3) {
                    Text(title).font(.hkCaption.weight(.semibold))
                    ForEach(channels, id: \.name) { channel in
                        Label(channel.name, icon: .record)
                            .labelStyle(.titleAndIcon)
                            .font(.hkMeta)
                            .foregroundStyle(channel.color)
                    }
                    Spacer()
                    Text("±\(scale, specifier: "%.3f")")
                        .font(.hkMeta.monospacedDigit())
                        .foregroundStyle(Theme.ink2)
                }
            }
            Canvas { context, size in
                let mid = size.height / 2
                var axis = Path()
                axis.move(to: CGPoint(x: 0, y: mid))
                axis.addLine(to: CGPoint(x: size.width, y: mid))
                context.stroke(axis, with: .color(Theme.hairline), lineWidth: Theme.hairlineWidth)

                let width = max(range.upperBound - range.lowerBound, 1e-3)
                for channel in channels {
                    var path = Path()
                    for (i, s) in visible.enumerated() {
                        let point = CGPoint(
                            x: (s.t - range.lowerBound) / width * size.width,
                            y: mid - s[keyPath: channel.value] / scale * (mid - 2))
                        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    context.stroke(path, with: .color(channel.color), lineWidth: 1.2)
                }
            }
            .frame(height: height)
            .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.r3, style: .continuous))
        }
    }
}

struct LevelMeter: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var value: Double
    var marker: Double?
    var tint: Color = Theme.signal

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.hairline)
                Capsule().fill(tint.gradient)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
                if let marker {
                    Rectangle().fill(Theme.ink)
                        .frame(width: Theme.ruleWidth)
                        .offset(x: geo.size.width * min(max(marker, 0), 1) - Theme.ruleWidth / 2)
                }
            }
        }
        .frame(height: Theme.s2)
        .animation(reduceMotion ? nil : .linear(duration: 0.08), value: value)
    }
}

/// Explicit hold control with a configurable app-local shortcut and an accessible action.
struct HoldToCaptureButton: View {
    var title: String
    var shortcut: String = "⌥⇧M"
    var isCapturing: Bool
    var isEnabled = true
    var onBegin: () -> Void
    var onEnd: () -> Void

    @State private var pressed = false

    var body: some View {
        VStack(spacing: Theme.figureGap) {
            Glyph(.record)
                .hushIconSize(Theme.iconXL)
                .symbolEffect(.pulse, isActive: isCapturing)
            Text(isCapturing ? "Capturing…" : title)
                .font(.hkHeadline)
            Text("Hold \(shortcut) or press and hold here")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.optionCardHeight)
        .surface(isCapturing ? .selected : .wellOutlined)
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : Theme.disabledOpacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isCapturing ? "Stop capture" : title)
        .accessibilityValue(isCapturing ? "Capturing" : isEnabled ? "Ready" : "Unavailable")
        .accessibilityHint("Press and hold to capture, or hold \(shortcut). Releasing ends the capture.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) {
            guard isEnabled else { return }
            if isCapturing { onEnd() } else { onBegin() }
        }
        .help("Hold \(shortcut) or press and hold here to capture")
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard isEnabled, !pressed else { return }
                    pressed = true
                    onBegin()
                }
                .onEnded { _ in
                    guard pressed else { return }
                    pressed = false
                    onEnd()
                })
        .onDisappear {
            guard pressed else { return }
            pressed = false
            onEnd()
        }
    }
}

struct MotionStatusBadge: View {
    var status: HeadphoneMotionService.Status
    var rate: Double

    var body: some View {
        Label {
            Text(status == .streaming ? "Motion · \(Int(rate.rounded())) Hz" : status.label)
                .font(.hkCallout.monospacedDigit())
        } icon: {
            SymbolGlyph(symbol, size: Theme.iconM)
                .foregroundStyle(color)
        }
        .help("Processed headphone-motion status")
    }

    private var symbol: String {
        switch status {
        case .streaming: "waveform.path"
        case .waiting: "headphones"
        case .denied: "hand.raised.slash"
        case .unsupported: "headphones.slash"
        case .error: "exclamationmark.triangle"
        }
    }

    private var color: Color {
        switch status {
        case .streaming: Theme.success
        case .waiting: Theme.finishing
        default: Theme.danger
        }
    }
}

// MARK: - Silent Lab

/// The four lab steps as one clickable progress strip, shown on every lab page. Wispr has no
/// equivalent; it keeps the AirPods study legible as a single path rather than four screens.
struct LabProgress: View {
    @Environment(AppModel.self) private var model

    private struct Step: Identifiable {
        var screen: AppModel.Screen
        var title: String
        var done: Bool
        var id: String { title }
    }

    private var steps: [Step] {
        let connected = model.motion.status == .streaming
        let trained = model.meetsTemplateProtocol(condition: .silent)
        let passed = model.isMotionInferenceEnabled
        return [
            Step(screen: .setup, title: "Connect", done: connected),
            Step(screen: .train, title: "Train", done: trained),
            Step(screen: .evaluate, title: "Evaluate", done: passed),
            Step(screen: .use, title: "Silent Use", done: passed && model.screen == .use),
        ]
    }

    var body: some View {
        HStack(spacing: Theme.s2) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let current = model.screen == step.screen
                Button {
                    model.screen = step.screen
                } label: {
                    HStack(spacing: Theme.s2) {
                        ZStack {
                            Circle()
                                .fill(step.done ? Theme.signal : current ? Theme.ink : Theme.well)
                            if step.done {
                                Glyph(.check)
                                    .hushIconSize(Theme.iconXS)
                                    .foregroundStyle(Theme.inverseInk)
                            } else {
                                Text("\(index + 1)")
                                    .font(.hkBadge.monospacedDigit())
                                    .foregroundStyle(current ? Theme.inverseInk : Theme.ink2)
                            }
                        }
                        .frame(width: Theme.iconColumn, height: Theme.iconColumn)
                        Text(step.title)
                            .font(.hkSubhead.weight(current ? .semibold : .regular))
                            .foregroundStyle(current ? Theme.ink : Theme.ink2)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.horizontal, Theme.s3)
                    .frame(height: Theme.fieldHeight)
                    .background(current ? Theme.card : .clear, in: Capsule())
                    .overlay(Capsule().strokeBorder(current ? Theme.hairline : .clear, lineWidth: Theme.hairlineWidth))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(current ? .isSelected : [])
                .accessibilityValue(step.done ? "Completed" : "Not completed")
                if index < steps.count - 1 {
                    Rectangle()
                        .fill(step.done ? Theme.signalEdge : Theme.hairline)
                        .frame(height: Theme.hairlineWidth)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(Theme.s1)
        .background(Theme.well, in: Capsule())
        .animation(Theme.snappy, value: model.screen)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Silent Lab progress")
    }
}

/// Live check that only the jaw moves. AirPods sense the whole head, so a nod looks like a word unless
/// the head stays still; takes and captures where it moved are refused.
struct HeadStillnessIndicator: View {
    var isMoving: Bool

    var body: some View {
        Label(isMoving ? "Head moving · keep still, move only your jaw" : "Head still",
              icon: isMoving ? .warning : .checkCircle)
            .font(.hkCaption)
            .foregroundStyle(isMoving ? Theme.finishing : Theme.ink3)
            .contentTransition(.symbolEffect(.replace))
            .animation(Theme.snappy, value: isMoving)
    }
}

/// Large lab hero: status glyph, title, one line, actions, and optional metrics on the right.
struct LabHero<Actions: View, Metrics: View>: View {
    var symbol: String
    var tint: Color
    var title: String
    var message: String
    @ViewBuilder var actions: Actions
    @ViewBuilder var metrics: Metrics

    var body: some View {
        HStack(alignment: .center, spacing: Theme.s5) {
            // The status glyph on its own, in its state colour: no tile behind it.
            SymbolGlyph(symbol, size: Theme.iconXL)
                .foregroundStyle(tint)
                .hushIconActive(true)
                .frame(width: Theme.controlHeight)
            VStack(alignment: .leading, spacing: Theme.titleGap) {
                Text(title).font(.hkDisplayBand).tracking(-0.2)
                Text(message)
                    .font(.hkCallout)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Theme.controlGap) { actions }
                    .padding(.top, Theme.s2)
            }
            Spacer(minLength: Theme.s4)
            metrics
        }
        .card(padding: Theme.cardPaddingL)
    }
}

/// Big number with a small label, for hero metrics.
struct HeroMetric: View {
    var value: String
    var label: String

    var body: some View {
        VStack(alignment: .trailing, spacing: Theme.s0) {
            Text(value)
                .font(.hkSheetTitle)
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink2)
        }
    }
}

// MARK: Sheets

/// Modal sheet frame shared by the editors: display title, one-line subtitle, close button,
/// content, then a footer with an optional note, Cancel and the primary action.
struct EditorSheet<Content: View>: View {
    var title: String
    var subtitle: String?
    var note: String?
    var primaryTitle: String
    var canSave = true
    var width: CGFloat = Theme.sheetWidth
    var onSave: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s5) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: Theme.s1) {
                    Text(title).font(.hkSheetTitle)
                    if let subtitle {
                        Text(subtitle).font(.hkCaption).foregroundStyle(Theme.ink2)
                    }
                }
                Spacer()
                Button("Close", icon: .close) { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle())
            }
            VStack(alignment: .leading, spacing: Theme.s4) { content }
            HStack(spacing: Theme.controlGap) {
                if let note {
                    Text(note).font(.hkCaption).foregroundStyle(Theme.ink3)
                }
                Spacer(minLength: Theme.s4)
                Button("Cancel") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button(primaryTitle, action: onSave)
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .padding(Theme.cardPaddingL)
        .frame(width: width)
        .background(Theme.sheet)
    }
}

/// A labelled field on `well` with a hairline border, matching the Languages search field.
/// `multiline` grows a vertical text field up to `lineLimit` lines instead of one line.
struct SheetField: View {
    var label: String
    var prompt: String
    @Binding var text: String
    var hint: String?
    var multiline = false
    var autofocus = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            Text(label).font(.hkRowTitle)
            Group {
                if multiline {
                    TextField(prompt, text: $text, axis: .vertical)
                        .lineLimit(5...10)
                } else {
                    TextField(prompt, text: $text)
                }
            }
            .textFieldStyle(.plain)
            .font(.hkBody)
            .focused($focused)
            .accessibilityLabel(label)
            .padding(.horizontal, Theme.s3)
            .padding(.vertical, Theme.s2)
            .frame(minHeight: Theme.controlHeight)
            .background(Theme.well, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .strokeBorder(focused ? Theme.signal : Theme.hairline,
                              lineWidth: focused ? Theme.selectedStroke : Theme.hairlineWidth))
            .animation(Theme.snappy, value: focused)
            if let hint {
                Text(hint)
                    .font(.hkCaption)
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { if autofocus { focused = true } }
    }
}

/// Inline validation message under a sheet's fields.
struct SheetNotice: View {
    var message: String

    var body: some View {
        Label(message, icon: .warning)
            .font(.hkCallout)
            .foregroundStyle(Theme.danger)
            .transition(.opacity)
    }
}

extension View {
    /// Inline `TextEditor` field: no stock text-view background, `card` fill and a hairline
    /// border at the control radius, so it reads the same in light and dark mode.
    func editorField() -> some View {
        scrollContentBackground(.hidden)
            .padding(Theme.s2)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: Theme.hairlineWidth))
    }
}

/// The one inline search field: glyph, plain text field and an optional close button on a
/// `card` fill with a hairline, `fieldHeight` tall so it sits level with icon buttons.
struct SearchField: View {
    var prompt: String
    @Binding var text: String
    /// Text width; nil fills the available width.
    var width: CGFloat? = Theme.searchWidth
    var accessibilityLabel: String? = nil
    /// Takes the keyboard as it appears, for a field that opens from a Search button.
    var autofocus = false
    /// Shown as a trailing ×, and run on Esc.
    var onClose: (() -> Void)? = nil
    /// A pane of the stage's light instead of a box on paper.
    var isOnStage = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: Theme.iconGap) {
            Glyph(.search).foregroundStyle(quiet)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .focused($focused)
                .frame(width: width)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .accessibilityLabel(accessibilityLabel ?? prompt)
                .onExitCommand { onClose?() }
            if let onClose {
                Button("Close search", icon: .close, action: onClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(quiet)
                    .frame(width: Theme.chipHeight, height: Theme.chipHeight)
                    .contentShape(Rectangle())
            }
        }
        .font(.hkCallout)
        .padding(.horizontal, Theme.s3)
        .frame(height: isOnStage ? Theme.stageButton : Theme.fieldHeight)
        .background(isOnStage ? Theme.stageGhost : Theme.card, in: shape)
        .overlay(shape.strokeBorder(isOnStage ? (focused ? Theme.heroGlow : Theme.stageGhostEdge)
                                        : focused ? Theme.signalEdge : Theme.hairline,
                                    lineWidth: Theme.hairlineWidth))
        .animation(Theme.fade, value: focused)
        .background {
            // ⌘F goes to whichever search is on the page.
            Button("Find") { focused = true }
                .keyboardShortcut("f")
                .opacity(0)
                .accessibilityHidden(true)
        }
        .task { if autofocus || onClose != nil { focused = true } }
    }

    private var quiet: Color { isOnStage ? Theme.stageInk2 : Theme.ink3 }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: isOnStage ? Theme.stageControlRadius : Theme.controlRadius, style: .continuous)
    }
}

// MARK: - Undo

/// "Dictation deleted · Undo": the quiet bar shown for a few seconds after something is deleted.
/// Deleting stays one click everywhere, because this puts it back. Give it an `.id` per deletion
/// so a second delete restarts the clock.
struct UndoBar: View {
    var message: String
    /// What the button does, for its tooltip and VoiceOver.
    var hint: String
    var seconds: Double = DeletedDictation.undoSeconds
    var onUndo: () -> Void
    var onExpire: () -> Void

    var body: some View {
        HStack(spacing: Theme.s2) {
            Glyph(.trash, size: Theme.iconS).foregroundStyle(Theme.ink3)
            Text(message)
                .font(.hkCaption)
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: Theme.s3)
            Button("Undo") { withAnimation(Theme.gentle) { onUndo() } }
                .buttonStyle(.plain)
                .font(.hkCaption.weight(.medium))
                .foregroundStyle(Theme.signal)
                .help(hint)
                .accessibilityHint(hint)
        }
        .padding(.horizontal, Theme.s4)
        .padding(.vertical, Theme.s2)
        .surface(.lifted)
        .task {
            AccessibilityNotification.Announcement(message).post()
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(Theme.gentle) { onExpire() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(message)
    }
}

// MARK: - Live words

/// A scroll area that stays with the newest words as they arrive. Scroll up to read back and it
/// stops following; return to the end and it follows again.
struct FollowingScroll<Content: View>: View {
    /// The growing text; each change is a reason to move to the end.
    var text: String
    @ViewBuilder var content: Content
    @State private var viewport: CGFloat = 0
    @State private var isAtEnd = true
    /// How far from the end still counts as reading the end: about two lines.
    private static var slack: CGFloat { 48 }
    private static var space: String { "followingScroll" }
    private static var end: String { "followingScrollEnd" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                    Color.clear.frame(height: Theme.hairlineWidth).id(Self.end)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).maxY } action: { bottom in
                    let atEnd = bottom <= viewport + Self.slack
                    if atEnd != isAtEnd { isAtEnd = atEnd }
                }
            }
            .coordinateSpace(name: Self.space)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewport = $0 }
            // `isAtEnd` still describes the layout from before these words arrived.
            .onChange(of: text) { if isAtEnd { proxy.scrollTo(Self.end, anchor: .bottom) } }
        }
    }
}

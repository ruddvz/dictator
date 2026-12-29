import SwiftUI

private enum PersonalizationSection: String, CaseIterable, Identifiable {
    case vocabulary = "Vocabulary"
    case snippets = "Snippets"
    case corrections = "Corrections"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .snippets: "text.quote"
        case .vocabulary: "character.book.closed"
        case .corrections: "arrow.left.arrow.right"
        }
    }

    var title: String { self == .vocabulary ? "Words" : rawValue }

    var addTitle: String {
        switch self {
        case .vocabulary: "Add word"
        case .snippets: "Add snippet"
        case .corrections: "Add correction"
        }
    }
}

private struct SnippetEntry: Identifiable, Equatable {
    var cue: String
    var expansion: String
    var id: String { cue.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }
}

private struct PersonalizationEditorRequest: Identifiable {
    var id = UUID()
    var section: PersonalizationSection
    var snippet: SnippetEntry?
    var term: String?
}

/// Something just removed from one of the lists, with how to put it back.
private struct RemovedEntry: Identifiable {
    let id = UUID()
    var name: String
    var restore: () -> Void
}

struct PersonalizationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.hubWindow) private var window
    @State private var section: PersonalizationSection = .vocabulary
    @State private var searching = false
    @State private var query = ""
    @State private var editor: PersonalizationEditorRequest?
    @State private var notice: String?
    @State private var wordListMessage: String?
    @State private var removed: RemovedEntry?

    private var snippets: [SnippetEntry] {
        model.dictationSnippets
            .split(whereSeparator: \.isNewline)
            .compactMap { rawLine in
                let parts = rawLine.components(separatedBy: "=>")
                guard parts.count >= 2 else { return nil }
                let cue = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let expansion = parts.dropFirst().joined(separator: "=>")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cue.isEmpty, !expansion.isEmpty else { return nil }
                return SnippetEntry(cue: cue, expansion: expansion)
            }
            .sorted { $0.cue.localizedStandardCompare($1.cue) == .orderedAscending }
    }

    private var vocabulary: [String] {
        DictationVocabulary.terms(from: model.dictationTerms)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var corrections: [SnippetEntry] {
        model.dictationCorrectionRules
            .split(whereSeparator: \.isNewline)
            .compactMap { rawLine in
                let parts = rawLine.components(separatedBy: "=>")
                guard parts.count >= 2 else { return nil }
                let cue = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let replacement = parts.dropFirst().joined(separator: "=>")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cue.isEmpty, !replacement.isEmpty else { return nil }
                return SnippetEntry(cue: cue, expansion: replacement)
            }
            .sorted { $0.cue.localizedStandardCompare($1.cue) == .orderedAscending }
    }

    private var filteredSnippets: [SnippetEntry] {
        guard !query.isEmpty else { return snippets }
        return snippets.filter { $0.cue.localizedCaseInsensitiveContains(query) || $0.expansion.localizedCaseInsensitiveContains(query) }
    }

    private var filteredVocabulary: [String] {
        guard !query.isEmpty else { return vocabulary }
        return vocabulary.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    private var filteredCorrections: [SnippetEntry] {
        guard !query.isEmpty else { return corrections }
        return corrections.filter {
            $0.cue.localizedCaseInsensitiveContains(query) || $0.expansion.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        HubPage(.personalization) {
            StageHeader("Vocabulary",
                        subtitle: "Names, shortcuts and fixes. You have the final word.") {
                if section == .vocabulary {
                    Button("Import…", icon: .download) { wordListMessage = model.importVocabularyWordList() }
                        .buttonStyle(StageGhostButtonStyle())
                        .help("Add words from a text or CSV file, one per line or separated by commas")
                    if !vocabulary.isEmpty {
                        Button("Export…", icon: .share) { wordListMessage = model.exportVocabularyWordList() }
                            .buttonStyle(StageGhostButtonStyle())
                            .help("Save your vocabulary as a text file, one word per line")
                    }
                }
                Button(section.addTitle, icon: .plus) {
                    editor = PersonalizationEditorRequest(section: section, snippet: nil, term: nil)
                }
                .buttonStyle(StageButtonStyle())
            }
        } content: {
            SheetScroll {
                UnderlineTabs(selection: $section,
                              options: PersonalizationSection.allCases.map { ($0, $0.title) },
                              count: { count(for: $0) })
                    .onChange(of: section) { _, _ in
                        query = ""
                        searching = false
                        removed = nil
                    }
                    // Level with the tabs' words, not with the words and the rule under them.
                    .overlay(alignment: .trailing) { searchControl.padding(.bottom, Theme.s2 + Theme.ruleWidth) }

                if let removed {
                    UndoBar(message: "“\(removed.name)” deleted", hint: "Put it back",
                            onUndo: {
                                removed.restore()
                                self.removed = nil
                            },
                            onExpire: { self.removed = nil })
                        .id(removed.id)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Group {
                    switch section {
                    case .snippets: snippetList
                    case .vocabulary: vocabularyList
                    case .corrections: correctionList
                    }
                }
                .animation(Theme.gentle, value: section)

                switch section {
                case .snippets: advancedSnippetEditor
                case .corrections: advancedCorrectionEditor
                case .vocabulary: EmptyView()
                }
            }
        }
        .task(id: model.wantsNewVocabularyWord) {
            guard model.wantsNewVocabularyWord else { return }
            model.wantsNewVocabularyWord = false
            section = .vocabulary
            editor = PersonalizationEditorRequest(section: .vocabulary, snippet: nil, term: nil)
        }
        .sheet(item: $editor) { request in
            PersonalizationEntryEditor(
                section: request.section,
                initialSnippet: request.snippet,
                initialTerm: request.term,
                onSave: { primary, secondary in
                    save(primary: primary, secondary: secondary, request: request)
                })
        }
        .alert("Couldn’t save that entry", isPresented: Binding(
            get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("OK", role: .cancel) { notice = nil }
        } message: {
            Text(notice ?? "Please try again.")
        }
        .alert("Word list", isPresented: Binding(
            get: { wordListMessage != nil }, set: { if !$0 { wordListMessage = nil } })) {
            Button("OK", role: .cancel) { wordListMessage = nil }
        } message: {
            Text(wordListMessage ?? "")
        }
    }

    private func count(for section: PersonalizationSection) -> Int {
        switch section {
        case .snippets: snippets.count
        case .vocabulary: vocabulary.count
        case .corrections: corrections.count
        }
    }

    /// Search is offered once there is something to search.
    @ViewBuilder
    private var searchControl: some View {
        if searching || !query.isEmpty {
            SearchField(prompt: "Search \(section.title.lowercased())", text: $query, autofocus: true) {
                withAnimation(Theme.snappy) {
                    query = ""
                    searching = false
                }
            }
            .transition(.opacity.combined(with: .move(edge: .trailing)))
        } else if count(for: section) > 0 {
            Button("Search", icon: .search) { withAnimation(Theme.snappy) { searching = true } }
                .buttonStyle(IconButtonStyle())
                .keyboardShortcut("f")
                .help("Search \(section.title.lowercased())")
        }
    }

    /// One row of snippets or corrections. A click opens it for editing; the same two actions show
    /// on hover, in the right-click menu, and to VoiceOver.
    private func entryRow<Leading: View>(_ name: String, edit: @escaping () -> Void, delete: @escaping () -> Void,
                                         @ViewBuilder leading: () -> Leading) -> some View {
        let remove = { withAnimation(Theme.gentle) { delete() } }
        let label = leading()
        return ListRow {
            // A real button, so the keyboard reaches it too.
            Button(action: edit) {
                label.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit")
            .accessibilityAction(named: "Delete", remove)
        } actions: {
            rowAction("Edit \(name)", .edit, perform: edit)
            rowAction("Delete \(name)", .trash, perform: remove)
        }
        .contextMenu {
            Button("Edit…", systemImage: "pencil", action: edit)
            Button("Delete", systemImage: "trash", role: .destructive, action: remove)
        }
    }

    /// As many columns as there is room for, four at most.
    private var columnCount: Int {
        let width = min(Theme.homeWidth, window.width - Theme.sidebarWidth - 2 * Theme.pageGutter)
        return max(2, min(4, Int((width + Theme.s6) / (Theme.recordColumn + Theme.s6))))
    }

    private var dictionary: some View {
        let columns = DictionaryColumns.columns(DictionaryColumns.entries(filteredVocabulary), count: columnCount)
        return HStack(alignment: .top, spacing: Theme.s6) {
            ForEach(0..<columnCount, id: \.self) { index in
                VStack(alignment: .leading, spacing: Theme.s5) {
                    ForEach(columns.indices.contains(index) ? columns[index] : []) { entry in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(entry.letter)
                                .font(.hkDocTitle)
                                .tracking(-1.3)
                                .foregroundStyle(Theme.signal)
                                .accessibilityAddTraits(.isHeader)
                            RowDivider().padding(.vertical, Theme.s1)
                            ForEach(entry.words, id: \.self) { word in
                                DictionaryWord(word: word) {
                                    editor = PersonalizationEditorRequest(section: .vocabulary, snippet: nil, term: word)
                                } delete: {
                                    withAnimation(Theme.gentle) { removeTerm(word) }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    @ViewBuilder
    private var snippetList: some View {
        if filteredSnippets.isEmpty {
            listEmpty(query.isEmpty ? "Say less, type more" : "No matching snippets",
                      query.isEmpty ? "Add a short cue and the text it should become." : "Try another cue or phrase.")
        } else {
            ListGroup {
                ForEach(filteredSnippets) { entry in
                    entryRow(entry.cue, edit: {
                        editor = PersonalizationEditorRequest(section: .snippets, snippet: entry, term: nil)
                    }, delete: { removeSnippet(entry) }) {
                        pair(Text("“\(entry.cue)”"), Text(entry.expansion))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var vocabularyList: some View {
        if filteredVocabulary.isEmpty && query.isEmpty {
            EmptyState(icon: .vocabulary, title: "Put in a word",
                       message: "Add names, product terms and jargon, and Dictator spells them the way you do.") {
                HStack(spacing: Theme.s2) {
                    ForEach(Self.sampleTerms, id: \.self) { term in
                        Button { addSample(term) } label: { Label(term, icon: .plus) }
                            .buttonStyle(SampleTermButtonStyle())
                            .help("Add \(term) to your vocabulary")
                    }
                }
            }
        } else if filteredVocabulary.isEmpty {
            listEmpty("No matching words", "Try another search.")
        } else {
            dictionary
        }
    }

    @ViewBuilder
    private var correctionList: some View {
        if filteredCorrections.isEmpty {
            listEmpty(query.isEmpty ? "Dictator stands to be corrected" : "No matching corrections",
                      query.isEmpty ? "Add what Dictator hears and what you meant." : "Try another phrase.")
        } else {
            ListGroup {
                ForEach(filteredCorrections) { rule in
                    entryRow(rule.cue, edit: {
                        editor = PersonalizationEditorRequest(section: .corrections, snippet: rule, term: nil)
                    }, delete: { removeCorrection(rule) }) {
                        pair(Text(rule.cue).strikethrough(color: Theme.signal).foregroundStyle(Theme.ink3), Text(rule.expansion))
                    }
                }
            }
        }
    }

    /// What is said, and what is written for it, in two columns down the page.
    private func pair(_ said: Text, _ written: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.s4) {
            said
                .font(.hkRecord)
                .lineLimit(1)
                .frame(width: Theme.railWidth, alignment: .leading)
            Glyph(.arrowRight, size: Theme.iconS).foregroundStyle(Theme.ink3)
            written
                .font(.hkRecord)
                .lineLimit(2)
        }
    }

    private func listEmpty(_ title: String, _ message: String) -> some View {
        EmptyState(icon: query.isEmpty ? HushIcon(symbol: section.symbol) ?? .vocabulary : .search, title: title, message: message)
    }

    /// Words people often teach a dictation app; one click adds one, which shows what the list is for.
    private static let sampleTerms = ["Dictator", "SwiftUI", "Figma"]

    private func addSample(_ term: String) {
        notice = save(primary: term, secondary: nil,
                      request: PersonalizationEditorRequest(section: .vocabulary, snippet: nil, term: nil))
    }

    private func rowAction(_ title: String, _ icon: HushIcon, perform: @escaping () -> Void) -> some View {
        Button(title, icon: icon, action: perform)
            .buttonStyle(IconButtonStyle())
            .help(title)
    }

    private var advancedSnippetEditor: some View {
        @Bindable var model = model
        return DisclosureGroup("Edit as text") {
            TextEditor(text: $model.dictationSnippets)
                .font(.hkBody.monospaced())
                .frame(minHeight: Theme.editorShort)
                .editorField()
                .accessibilityLabel("Spoken snippets")
                .accessibilityHint("Enter one spoken cue and expansion per line.")
                .padding(.top, Theme.s2)
            Text("One per line: spoken cue => expanded phrase. Use this editor to repair malformed older entries.")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink2)
            let validation = DictationSnippetExpander.validation(for: model.dictationSnippets)
            Label(validation.invalidLines.isEmpty
                  ? "\(validation.validCount) ready"
                  : "\(validation.validCount) ready. Check line\(validation.invalidLines.count == 1 ? "" : "s") \(validation.invalidLines.map(String.init).joined(separator: ", ")).",
                  icon: validation.invalidLines.isEmpty ? .checkCircle : .warning)
                .font(.hkCaption)
                .foregroundStyle(validation.invalidLines.isEmpty ? Theme.ink2 : Theme.danger)
        }
        .font(.hkCallout)
        .tint(Theme.ink2)
    }

    private var advancedCorrectionEditor: some View {
        @Bindable var model = model
        return DisclosureGroup("Edit as text") {
            TextEditor(text: $model.dictationCorrectionRules)
                .font(.hkBody.monospaced())
                .frame(minHeight: Theme.editorShort)
                .editorField()
                .accessibilityLabel("Correction rules")
                .accessibilityHint("Enter one recognized phrase and its correction per line.")
                .padding(.top, Theme.s2)
            Text("One per line: recognized phrase => corrected phrase. Matches are case-insensitive and respect whole-word boundaries. Raw recognition remains available to restore.")
                .font(.hkCaption)
                .foregroundStyle(Theme.ink2)
            let validation = DictationCorrectionRules.validation(for: model.dictationCorrectionRules)
            Label(validation.invalidLines.isEmpty
                  ? "\(validation.validCount) ready"
                  : "\(validation.validCount) ready. Check line\(validation.invalidLines.count == 1 ? "" : "s") \(validation.invalidLines.map(String.init).joined(separator: ", ")).",
                  icon: validation.invalidLines.isEmpty ? .checkCircle : .warning)
                .font(.hkCaption)
                .foregroundStyle(validation.invalidLines.isEmpty ? Theme.ink2 : Theme.danger)
        }
        .font(.hkCallout)
        .tint(Theme.ink2)
    }

    private func save(primary: String, secondary: String?, request: PersonalizationEditorRequest) -> String? {
        if request.section == .vocabulary {
            let term = primary.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !term.isEmpty, !term.contains(","), !term.contains(where: \.isNewline) else {
                return "Enter one word or phrase without commas or line breaks."
            }
            let original = request.term
            let existing = vocabulary.first {
                $0.compare(term, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame &&
                    $0.compare(original ?? "", options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
            }
            guard existing == nil else { return "That word is already in your vocabulary." }
            var terms = DictationVocabulary.terms(from: model.dictationTerms)
            if let original {
                terms.removeAll { $0.compare(original, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
            }
            terms.append(term)
            model.dictationTerms = DictationVocabulary.encode(terms)
            return nil
        }

        let cue = primary.trimmingCharacters(in: .whitespacesAndNewlines)
        let expansion = (secondary ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = "\(cue) => \(expansion)"
        let isCorrection = request.section == .corrections
        let validation = isCorrection
            ? DictationCorrectionRules.validation(for: candidate)
            : DictationSnippetExpander.validation(for: candidate)
        guard validation.validCount == 1, validation.invalidLines.isEmpty else {
            return isCorrection
                ? "Enter a recognized phrase and its correction on one line."
                : "Enter a cue and its expanded phrase on one line."
        }
        let existingEntries = isCorrection ? corrections : snippets
        let duplicate = existingEntries.contains {
            $0.cue.compare(cue, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame &&
                $0.cue.compare(request.snippet?.cue ?? "", options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
        }
        guard !duplicate else {
            return isCorrection ? "A correction for that phrase already exists." : "A snippet with that cue already exists."
        }

        let currentDefinitions = isCorrection ? model.dictationCorrectionRules : model.dictationSnippets
        var lines = currentDefinitions.components(separatedBy: .newlines)
        if let oldCue = request.snippet?.cue {
            lines.removeAll { line in
                let parts = line.components(separatedBy: "=>")
                return parts.count >= 2 && parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                    .compare(oldCue, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }
        }
        lines.append(candidate)
        let updated = lines.filter { !$0.isEmpty }.joined(separator: "\n")
        if isCorrection { model.dictationCorrectionRules = updated }
        else { model.dictationSnippets = updated }
        return nil
    }

    private func removeSnippet(_ entry: SnippetEntry) {
        model.dictationSnippets = Self.removing(entry.cue, from: model.dictationSnippets)
        removed = RemovedEntry(name: entry.cue) {
            restore(entry.cue, entry.expansion, section: .snippets)
        }
    }

    /// `definitions` without the lines for `cue`; lines that don't parse stay for the text editor.
    private static func removing(_ cue: String, from definitions: String) -> String {
        definitions.components(separatedBy: .newlines).filter { line in
            let parts = line.components(separatedBy: "=>")
            guard parts.count >= 2 else { return true }
            return parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                .compare(cue, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
        }
        .joined(separator: "\n")
    }

    /// Undo goes through the same save as the editor, so it can't add a duplicate.
    private func restore(_ primary: String, _ secondary: String?, section: PersonalizationSection) {
        notice = save(primary: primary, secondary: secondary,
                      request: PersonalizationEditorRequest(section: section, snippet: nil, term: nil))
    }

    private func removeTerm(_ term: String) {
        model.dictationTerms = DictationVocabulary.encode(
            DictationVocabulary.terms(from: model.dictationTerms).filter {
                $0.compare(term, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame
            })
        removed = RemovedEntry(name: term) {
            restore(term, nil, section: .vocabulary)
        }
    }

    private func removeCorrection(_ rule: SnippetEntry) {
        model.dictationCorrectionRules = Self.removing(rule.cue, from: model.dictationCorrectionRules)
        removed = RemovedEntry(name: rule.cue) {
            restore(rule.cue, rule.expansion, section: .corrections)
        }
    }
}

/// A word in the dictionary. A click opens it; the bin on hover and the right-click menu delete it.
private struct DictionaryWord: View {
    var word: String
    var edit: () -> Void
    var delete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: Theme.s1) {
            Button(action: edit) {
                Text(word)
                    .font(.hkRecord)
                    .foregroundStyle(hovering ? Theme.signal : Theme.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: Theme.fieldHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(word)
            .accessibilityHint("Edit")
            .accessibilityAction(named: "Delete", delete)
            Button("Delete \(word)", icon: .trash, action: delete)
                .buttonStyle(IconButtonStyle())
                .opacity(hovering ? 1 : 0)
                .accessibilityHidden(true)
        }
        .onHover { hovering = $0 }
        .animation(Theme.fade, value: hovering)
        .contextMenu {
            Button("Edit…", systemImage: "pencil", action: edit)
            Button("Delete", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}

private struct PersonalizationEntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    let section: PersonalizationSection
    let initialSnippet: SnippetEntry?
    let initialTerm: String?
    let onSave: (String, String?) -> String?

    @State private var cue: String
    @State private var expansion: String
    @State private var term: String
    @State private var validationMessage: String?

    init(section: PersonalizationSection, initialSnippet: SnippetEntry?, initialTerm: String?,
         onSave: @escaping (String, String?) -> String?) {
        self.section = section
        self.initialSnippet = initialSnippet
        self.initialTerm = initialTerm
        self.onSave = onSave
        _cue = State(initialValue: initialSnippet?.cue ?? "")
        _expansion = State(initialValue: initialSnippet?.expansion ?? "")
        _term = State(initialValue: initialTerm ?? "")
    }

    var body: some View {
        EditorSheet(title: editorTitle, subtitle: editorSubtitle,
                    note: section == .vocabulary ? "Stays on this Mac." : nil,
                    primaryTitle: "Save", canSave: canSave, onSave: save) {
            if section == .vocabulary {
                SheetField(label: "Word or phrase", prompt: "For example: Dictator", text: $term,
                           hint: "Used as an on-device recognition hint.", autofocus: true)
            } else {
                SheetField(label: section == .corrections ? "Recognized phrase" : "Spoken cue",
                           prompt: section == .corrections ? "For example: dictate her" : "For example: my email",
                           text: $cue,
                           hint: section == .corrections
                               ? "Replaces whole-word matches in the transcript."
                               : "Matched when you say it at the end of a phrase.",
                           autofocus: true)
                SheetField(label: section == .corrections ? "Use instead" : "Expanded phrase",
                           prompt: section == .corrections ? "For example: Wispr Flow" : "Text to insert into the transcript",
                           text: $expansion, multiline: section == .snippets)
            }
            if let validationMessage {
                SheetNotice(message: validationMessage)
            }
        }
        .animation(Theme.snappy, value: validationMessage)
    }

    private var canSave: Bool {
        section == .vocabulary
            ? !term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            : !cue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !expansion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        let message = section == .vocabulary ? onSave(term, nil) : onSave(cue, expansion)
        if let message { validationMessage = message } else { dismiss() }
    }

    private var editorSubtitle: String {
        switch section {
        case .snippets: "Say a cue and Dictator types the full text."
        case .vocabulary: "Names and terms Dictator should spell your way."
        case .corrections: "Fix a word recognition keeps getting wrong."
        }
    }

    private var editorTitle: String {
        switch section {
        case .snippets: initialSnippet == nil ? "New snippet" : "Edit snippet"
        case .vocabulary: initialTerm == nil ? "Add word" : "Edit word"
        case .corrections: initialSnippet == nil ? "New correction" : "Edit correction"
        }
    }
}

/// A word you could add, drawn as a dashed sage outline so it reads as a suggestion, not an entry.
private struct SampleTermButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hkControl)
            .foregroundStyle(Theme.ink)
            .hushIconSize(Theme.iconS)
            .padding(.horizontal, Theme.s3)
            .frame(height: Theme.fieldHeight)
            .background(hovering ? Theme.signalSoft : .clear,
                        in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                .strokeBorder(Theme.signalEdge, style: StrokeStyle(lineWidth: Theme.hairlineWidth, dash: Theme.dash)))
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .scaleEffect(Theme.pressed(configuration.isPressed, scale: 0.97, reduceMotion: reduceMotion))
            .onHover { hovering = $0 }
            .animation(Theme.fade, value: hovering)
    }
}

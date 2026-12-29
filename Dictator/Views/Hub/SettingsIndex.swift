import SwiftUI

/// Every setting by name, so the search field can find it whichever section it lives in.
/// `SettingsIndexTests` checks each title against `SettingsView.swift`, so a renamed row can't
/// leave a stale result behind.
enum SettingsIndex {
    struct Entry: Identifiable, Equatable {
        var title: String
        var section: SettingsView.Section
        /// Other words people look for it by.
        var keywords = ""
        var id: String { "\(section.rawValue)/\(title)" }
    }

    static let entries: [Entry] = [
        Entry(title: "Language", section: .dictation, keywords: "speech english locale"),
        Entry(title: "Speech engine", section: .dictation, keywords: "parakeet apple model accuracy"),
        Entry(title: "Microphone", section: .dictation, keywords: "input device mic airpods"),
        Entry(title: "Preferred microphones", section: .dictation, keywords: "input order priority airpods"),
        Entry(title: "Dictation bar", section: .dictation, keywords: "pill floating hide show"),
        Entry(title: "Bar at rest", section: .dictation, keywords: "pill idle hide"),
        Entry(title: "Sounds", section: .dictation, keywords: "cue audio volume"),
        Entry(title: "Dictation key", section: .shortcuts, keywords: "fn globe hotkey keyboard shortcut"),
        Entry(title: "Paste last dictation", section: .shortcuts, keywords: "hotkey clipboard"),
        Entry(title: "Edit selected text by voice", section: .shortcuts, keywords: "rewrite hotkey transform"),
        Entry(title: "Paste again", section: .shortcuts, keywords: "insert repeat hotkey"),
        Entry(title: "Undo the last insertion", section: .shortcuts, keywords: "revert hotkey"),
        Entry(title: "Spoken corrections", section: .cleanup, keywords: "scratch that backtrack no actually"),
        Entry(title: "Remove filler words", section: .cleanup, keywords: "um uh stutter"),
        Entry(title: "Polish with Apple Intelligence", section: .cleanup, keywords: "ai punctuation model"),
        Entry(title: "Use nearby text for names", section: .cleanup, keywords: "context spelling"),
        Entry(title: "Vocabulary", section: .cleanup, keywords: "words names jargon"),
        Entry(title: "App profiles", section: .cleanup, keywords: "per app automatic"),
        Entry(title: "Launch at login", section: .system, keywords: "startup open start"),
        Entry(title: "Always show in Dock", section: .system, keywords: "icon menu bar"),
        Entry(title: "Mute audio while dictating", section: .system, keywords: "music volume pause"),
        Entry(title: "How quiet", section: .system, keywords: "lower duck volume music mute 15%"),
        Entry(title: "Theme", section: .appearance, keywords: "dark light mode colour color"),
        Entry(title: "Dictation bar style", section: .appearance,
              keywords: "pill look silk contour dictated line words og original classic black white monochrome colour color"),
        Entry(title: "Type where your cursor is", section: .insertion, keywords: "insert accessibility permission"),
        Entry(title: "Paste fallback", section: .insertion, keywords: "clipboard chrome electron"),
        Entry(title: "Type as you speak", section: .insertion, keywords: "live streaming"),
        Entry(title: "Keep recent dictations", section: .data, keywords: "history save privacy"),
        Entry(title: "Delete transcripts after", section: .data, keywords: "retention history privacy"),
        Entry(title: "Session logs", section: .data, keywords: "diagnostics folder"),
        Entry(title: "Personal data backup", section: .data, keywords: "export import"),
        Entry(title: "Licenses and attribution", section: .about, keywords: "open source version notices"),
    ]

    /// Settings that hold every word of the query, those whose name starts with it first.
    static func matches(_ query: String) -> [Entry] {
        let words = fold(query).split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return [] }
        let found = entries.filter { entry in
            let text = fold("\(entry.title) \(entry.section.title) \(entry.keywords)")
            return words.allSatisfy { text.contains($0) }
        }
        let start = fold(query).trimmingCharacters(in: .whitespaces)
        return found.filter { fold($0.title).hasPrefix(start) } + found.filter { !fold($0.title).hasPrefix(start) }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

/// What the search found, in place of the section. A click opens the section it lives in.
struct SettingsResults: View {
    var query: String
    var open: (SettingsIndex.Entry) -> Void

    var body: some View {
        let matches = SettingsIndex.matches(query)
        if matches.isEmpty {
            EmptyState(icon: .search, title: "No matches", message: "No setting matches “\(query)”. Try another word.")
        } else {
            ListGroup {
                ForEach(matches) { entry in
                    Button { open(entry) } label: {
                        ListRow {
                            Glyph(entry.section.icon, size: Theme.iconL)
                                .foregroundStyle(Theme.signal)
                                .frame(width: Theme.iconColumn)
                            Text(entry.title).font(.hkRowTitle)
                            Text(entry.section.title).font(.hkCallout).foregroundStyle(Theme.ink2)
                        } actions: {
                            Glyph(.chevronRight, size: Theme.iconXS).foregroundStyle(Theme.ink3)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens \(entry.section.title)")
                }
            }
        }
    }
}

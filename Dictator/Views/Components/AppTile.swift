import AppKit
import SwiftUI

/// The icon of the app a dictation went into, so a day's history can be read at a glance.
/// History keeps only the app's name, so the icon is looked up by it on this Mac; an app that
/// isn't here gets its initial, and a dictation kept in Dictator gets the microphone.
struct AppTile: View {
    var appName: String?
    var size: CGFloat = Theme.iconTile

    private var name: String? {
        let trimmed = appName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        Group {
            if let name, let icon = AppIconLookup.icon(named: name) {
                // App icons carry their own margin, so they fill the tile edge to edge.
                Image(nsImage: icon).resizable().scaledToFit()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size / 4, style: .continuous).fill(Theme.signalSoft)
                    if let initial = name?.first {
                        Text(String(initial).uppercased()).font(.display(size * 0.56))
                    } else {
                        Glyph(.mic, size: size / 2)
                    }
                }
                .foregroundStyle(Theme.signal)
                .padding(Theme.s0)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Finds an installed app's icon from its display name. Each name is looked up once per launch.
@MainActor
enum AppIconLookup {
    private static var found: [String: NSImage?] = [:]

    static func icon(named name: String) -> NSImage? {
        if let known = found[name] { return known }
        let icon = lookUp(name)
        found[name] = .some(icon)
        return icon
    }

    private static func lookUp(_ name: String) -> NSImage? {
        // A running app matches by the name History saved, which can differ from its file's
        // ("Code" is Visual Studio Code.app).
        if let running = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == name }) {
            return running.icon
        }
        // A name is never a path: "../" and the like must not leave these folders.
        guard !name.contains("/") else { return nil }
        let path = folders.map { "\($0)/\(name).app" }.first { FileManager.default.fileExists(atPath: $0) }
        return path.map { NSWorkspace.shared.icon(forFile: $0) }
    }

    private static let folders = ["/Applications", "/System/Applications", "/System/Applications/Utilities",
                                  "/System/Library/CoreServices", NSHomeDirectory() + "/Applications"]
}

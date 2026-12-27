import Foundation

/// Which Dictator this is. The number and name come from `project.yml`; `package-app.sh` adds the
/// build number (how many commits) and the commit itself, so no two builds read the same.
struct AppVersion: Equatable, Sendable {
    /// "2.0.0"
    var number: String
    /// "Silk"
    var name: String
    var build: String
    /// Seven characters, and a "+" when the build had changes that weren't committed.
    var commit: String

    static let current = AppVersion(info: Bundle.main.infoDictionary ?? [:])

    init(info: [String: Any]) {
        func read(_ key: String) -> String {
            let value = (info[key] as? String ?? "").trimmingCharacters(in: .whitespaces)
            // A build setting that was never filled in is not a version.
            return value.hasPrefix("$(") ? "" : value
        }
        number = read("CFBundleShortVersionString")
        name = read("DictatorReleaseName")
        build = read("CFBundleVersion")
        commit = read("DictatorCommit")
    }

    /// "Version 2.0.0 Silk, build 212 (755c6dc)"
    var line: String {
        var line = "Version \(number.isEmpty ? "unknown" : number)"
        if !name.isEmpty { line += " \(name)" }
        if !build.isEmpty { line += ", build \(build)" }
        if !commit.isEmpty { line += " (\(commit))" }
        return line
    }
}

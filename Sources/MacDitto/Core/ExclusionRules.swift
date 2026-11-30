import Foundation

/// Ditto's "Exclude clips by Regular Expressions" mechanism.
///
/// Ditto has no built-in password detector. Instead it keeps a list of
/// (Regular Expression, Process Name) pairs; when copied text matches the
/// regex *and* the copying app matches the process name, the clip is not
/// saved. An empty process name or `*` matches any app.
///
/// This is the Ditto-equivalent way to keep passwords and other sensitive
/// content out of the clipboard history.
public struct ExclusionRule: Codable, Hashable, Identifiable {
    public var id: UUID = UUID()
    /// The regular expression the clipboard text must match.
    public var pattern: String
    /// The app that produced the copy. Empty or `*` matches any app.
    public var processName: String
    public var isEnabled: Bool

    public init(pattern: String, processName: String = "", isEnabled: Bool = true) {
        self.pattern = pattern
        self.processName = processName
        self.isEnabled = isEnabled
    }

    /// Whether this rule excludes the given clipboard text copied from `app`.
    public func matches(text: String, appName: String?) -> Bool {
        guard isEnabled, !pattern.isEmpty else { return false }

        // Process check: empty or "*" means any app.
        if !processName.isEmpty && processName != "*" {
            guard let appName, appName.localizedCaseInsensitiveContains(processName) else {
                return false
            }
        }

        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return false
        }
        let range = NSRange(text.startIndex..., in: text)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }
}

/// Stores the exclusion rules and applies them to incoming clipboard content.
public final class ExclusionRules: ObservableObject {

    @Published public var rules: [ExclusionRule] {
        didSet { save() }
    }

    private let defaultsKey = "ExclusionRules"

    public init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([ExclusionRule].self, from: data) {
            rules = decoded
        } else {
            rules = []
        }
    }

    /// Whether the given clipboard content should be discarded.
    public func shouldExclude(text: String, appName: String?) -> Bool {
        rules.contains { $0.matches(text: text, appName: appName) }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}

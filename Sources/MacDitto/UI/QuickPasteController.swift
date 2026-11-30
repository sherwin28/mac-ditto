import SwiftUI
import AppKit

/// The state of the clipboard popup.
///
/// The popup is hosted in an AppKit panel that never takes the focus away
/// from the application the user is working in, so its keyboard is read from
/// the global event tap instead of from the view hierarchy. The state the
/// keys act on therefore lives in a reference type that both the SwiftUI view
/// and the tap can reach.
@MainActor
final class QuickPasteController: ObservableObject {

    // MARK: - State

    /// The currently highlighted clip.
    @Published var selection: UUID?
    /// The search text (Ditto's "Find As You Type" box).
    @Published var searchText: String = ""
    /// Whether the "Show Starred Clips" filter is active.
    @Published var showOnlyFavorites = false

    /// Set when the user asks to view the full description.
    @Published var viewingClip: Clip?
    /// Set when the user asks to edit a clip.
    @Published var editingClip: Clip?
    /// Ditto's Compare workflow: pick a left clip, then a right clip.
    @Published var compareLeftClip: Clip?
    @Published var compareRightClip: Clip?
    @Published var showingCompare = false

    // MARK: - Dependencies

    let store: ClipStore
    let options: Options

    /// Called with the clip to paste and the options for that paste.
    var onPaste: (Clip, PasteOptions) -> Void
    /// Called when the popup should close.
    var onDismiss: () -> Void

    init(
        store: ClipStore,
        options: Options,
        onPaste: @escaping (Clip, PasteOptions) -> Void = { _, _ in },
        onDismiss: @escaping () -> Void = {}
    ) {
        self.store = store
        self.options = options
        self.onPaste = onPaste
        self.onDismiss = onDismiss
    }

    // MARK: - Filtering

    /// The clips the popup shows, after the favourites filter and the search.
    var filteredClips: [Clip] {
        // When a group is open, show that group's clips; otherwise show the
        // top level.
        var result = store.clips(inGroup: store.currentGroupID)

        if showOnlyFavorites {
            result = result.filter(\.isFavorite)
        }

        guard !searchText.isEmpty else { return result }
        return result.filter { matches($0, searchText) }
    }

    /// The clip the keyboard acts on.
    var selectedClip: Clip? {
        filteredClips.first { $0.id == selection }
    }

    /// Whether a sheet is open on top of the popup.
    var hasOpenSheet: Bool {
        viewingClip != nil || editingClip != nil || showingCompare
    }

    /// Ditto's search options: description search, full-text search and
    /// simple/regex/wildcard matching.
    func matches(_ clip: Clip, _ query: String) -> Bool {
        let haystack: String

        if options.searchFullText {
            haystack = clip.searchableText
        } else if options.searchDescription {
            haystack = clip.description
        } else {
            haystack = clip.searchableText
        }

        if options.regExTextSearch {
            let flags: NSRegularExpression.Options = options.regexCaseInsensitive ? [.caseInsensitive] : []
            guard let regex = try? NSRegularExpression(pattern: query, options: flags) else {
                return haystack.localizedCaseInsensitiveContains(query)
            }
            let range = NSRange(haystack.startIndex..., in: haystack)
            return regex.firstMatch(in: haystack, options: [], range: range) != nil
        }

        if options.wildcardSearch {
            let pattern = NSRegularExpression.escapedPattern(for: query)
                .replacingOccurrences(of: "\\*", with: ".*")
                .replacingOccurrences(of: "\\?", with: ".")
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                return haystack.localizedCaseInsensitiveContains(query)
            }
            let range = NSRange(haystack.startIndex..., in: haystack)
            return regex.firstMatch(in: haystack, options: [], range: range) != nil
        }

        if options.simpleTextSearch {
            return haystack.localizedCaseInsensitiveContains(query)
        }

        // Default: case-insensitive containment.
        return haystack.localizedCaseInsensitiveContains(query)
    }

    // MARK: - Actions

    /// Pastes the given clip, or the selected one.
    ///
    /// Falls back to the newest clip when nothing is selected, so that Enter
    /// always pastes something. The pasted clip moves to the front of the
    /// history — the list reads "most recently used first".
    func pasteSelected(_ clip: Clip? = nil) {
        let target = clip ?? selectedClip ?? filteredClips.first
        guard let target else { return }
        onPaste(target, PasteOptions())
    }

    /// Toggles the favourite flag of the selected clip.
    func toggleFavoriteOnSelection() {
        guard let target = selectedClip else { return }
        store.toggleFavorite(target)
    }

    /// Toggles the "Show Starred Clips" filter.
    func toggleFavoritesOnly() {
        showOnlyFavorites.toggle()
    }

    /// Moves the selection by `delta` entries.
    func moveSelection(by delta: Int) {
        let clips = filteredClips
        guard !clips.isEmpty else { return }
        guard let current = selection, let index = clips.firstIndex(where: { $0.id == current }) else {
            selection = clips.first?.id
            return
        }
        let next = min(max(0, index + delta), clips.count - 1)
        selection = clips[next].id
    }

    /// Puts the selection on the first clip of the current filter.
    func selectFirstMatch() {
        selection = filteredClips.first?.id
    }

    // MARK: - Keyboard handling

    /// Ditto's keyboard model, applied to the popup:
    /// - Up/Down: move selection
    /// - Return: paste selected
    /// - Shift+Return: paste as plain text
    /// - Escape: close
    /// - Ctrl+1..0: paste the Nth clip
    /// - typing: filter the list as you type
    ///
    /// - Returns: true when the event was consumed. The caller has to swallow
    ///   the event then, so that it does not reach the application the user
    ///   is working in.
    func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        let hasCommand = flags.contains(.command)
        let hasControl = flags.contains(.control)

        switch event.keyCode {
        case 126, 116:  // up, page up
            moveSelection(by: -1)
            return true
        case 125, 121:  // down, page down
            moveSelection(by: 1)
            return true
        case 36, 76:    // return, keypad enter
            // Ditto: Shift+Enter pastes CF_TEXT (plain text) only.
            if hasCommand || flags.contains(.shift) {
                if let target = selectedClip {
                    onPaste(target, PasteOptions(plainTextOnly: true))
                }
            } else {
                pasteSelected()
            }
            return true
        case 53:        // escape
            onDismiss()
            return true
        case 99:        // F3 — View Full Description
            if let target = selectedClip {
                viewingClip = target
            }
            return true
        case 51:        // backspace
            // Backspace edits the search text; on an empty search it goes to
            // the parent group (Ditto).
            if !searchText.isEmpty {
                searchText.removeLast()
                selectFirstMatch()
                return true
            }
            if store.currentGroupID != nil {
                store.goToParentGroup()
                selection = nil
                return true
            }
            return false
        default:
            break
        }

        // Ctrl+1..0 and Cmd+1..0 paste the Nth clip (Ditto's "first ten hotkeys").
        if hasControl || hasCommand, let number = Self.hotKeyNumber(for: event) {
            let index = number - 1 + max(0, options.firstTenHotKeysStart - 1)
            if index >= 0 && index < filteredClips.count {
                onPaste(filteredClips[index], PasteOptions())
            }
            return true
        }

        // Ditto's internal clip clipboard: Ctrl-X / Ctrl-C / Ctrl-V move clips
        // between groups. This deliberately bypasses the system clipboard.
        if hasControl {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "x":
                if let target = selectedClip {
                    store.cutToGroupClipboard([target])
                    selection = nil
                }
                return true
            case "c":
                if let target = selectedClip {
                    store.copyToGroupClipboard([target])
                }
                return true
            case "v":
                store.pasteFromGroupClipboard()
                return true
            case "g":
                // Ctrl-G toggles the group hierarchy view.
                store.currentGroupID = store.currentGroupID == nil
                    ? store.groups.first?.id
                    : nil
                selection = nil
                return true
            default:
                break
            }
        }

        // Plain typing filters the list as you type (Ditto's "Find As You
        // Type"). The characters are swallowed, so they reach the search box
        // instead of the application the user is working in.
        if !hasCommand, !hasControl, let characters = event.characters {
            let text = String(characters).filter { character in
                !character.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
            }
            if !text.isEmpty {
                searchText.append(text)
                selectFirstMatch()
                return true
            }
        }

        return false
    }

    /// The number of the "first ten hotkeys" a key event stands for.
    private static func hotKeyNumber(for event: NSEvent) -> Int? {
        guard let characters = event.charactersIgnoringModifiers else { return nil }
        switch characters {
        case "1": return 1
        case "2": return 2
        case "3": return 3
        case "4": return 4
        case "5": return 5
        case "6": return 6
        case "7": return 7
        case "8": return 8
        case "9": return 9
        case "0": return 10
        default: return nil
        }
    }
}

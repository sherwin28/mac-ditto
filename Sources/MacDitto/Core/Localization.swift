import Foundation

/// Localisation helpers.
///
/// The app ships with Simplified Chinese as the default language and English
/// as an alternative. The user can pick either from *Preferences → General*.
///
/// Strings are kept in Swift tables rather than `.strings` files so that they
/// are type-checked and easy to keep in sync with the code. A missing
/// translation falls back to the English text, and then to the key itself, so
/// a typo never leaves the UI blank.
public enum Localization {

    /// The languages the app supports.
    public enum Language: String, CaseIterable, Identifiable {
        case simplifiedChinese = "zh-Hans"
        case english = "en"

        public var id: String { rawValue }

        /// The name shown in the language picker, in that language.
        public var displayName: String {
            switch self {
            case .simplifiedChinese: return "简体中文"
            case .english: return "English"
            }
        }

        /// The language used when the system language is not supported.
        public static let fallback: Language = .simplifiedChinese
    }

    // MARK: - Lookup

    /// The language currently in effect.
    ///
    /// Simplified Chinese is the default. The user can switch to English in
    /// *Preferences → General → Language*; the choice is remembered.
    public static var current: Language {
        if let raw = UserDefaults.standard.string(forKey: "AppLanguage"),
           let language = Language(rawValue: raw) {
            return language
        }
        return .fallback
    }

    /// Switches the language and posts a notification so the UI can refresh.
    public static func setLanguage(_ language: Language) {
        UserDefaults.standard.set(language.rawValue, forKey: "AppLanguage")
        NotificationCenter.default.post(name: .languageDidChange, object: nil)
    }

    /// The translated text for a key.
    public static func text(_ key: String) -> String {
        let language = current
        if let value = table(for: language)[key], !value.isEmpty {
            return value
        }
        if let value = table(for: .english)[key], !value.isEmpty {
            return value
        }
        return key
    }

    /// The translated text for a key, with arguments substituted.
    ///
    /// Placeholders use `{name}` and are replaced positionally by the
    /// arguments, in order.
    public static func text(_ key: String, _ arguments: any CVarArg...) -> String {
        var result = text(key)
        for argument in arguments {
            result = substituteFirstPlaceholder(in: result, with: String(describing: argument))
        }
        return result
    }

    /// Replaces the first `{…}` placeholder with the given value.
    private static func substituteFirstPlaceholder(in template: String, with value: String) -> String {
        guard let start = template.firstIndex(of: "{"),
              let end = template[start...].firstIndex(of: "}") else {
            return template
        }
        var result = template
        result.replaceSubrange(start...end, with: value)
        return result
    }

    private static func table(for language: Language) -> [String: String] {
        switch language {
        case .simplifiedChinese: return ChineseStrings.table
        case .english: return EnglishStrings.table
        }
    }
}

public extension Notification.Name {
    /// Posted when the user changes the app language.
    static let languageDidChange = Notification.Name("MacDittoLanguageDidChange")
}

// MARK: - SwiftUI conveniences

import SwiftUI

/// A short alias for looking up a translated string.
///
/// ```swift
/// Text(L("menu.paste"))
/// ```
public func L(_ key: String) -> String {
    Localization.text(key)
}

/// A short alias for looking up a translated string with substitutions.
public func L(_ key: String, _ arguments: any CVarArg...) -> String {
    Localization.text(key, arguments)
}

/// A view that redraws itself when the app language changes.
public struct LocalizedView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        content()
            .id(Localization.current)
            .environment(\.locale, Locale(identifier: Localization.current.rawValue))
            .onReceive(NotificationCenter.default.publisher(for: .languageDidChange)) { _ in
                // The `id` change above rebuilds the subtree.
            }
    }
}

// MARK: - English (fallback)

/// The English strings. These are also the fallback for any key that has no
/// translation yet.
enum EnglishStrings {
    static let table: [String: String] = [
        // General
        "tab.general": "General",
        "tab.keyboard": "Keyboard",
        "tab.copyBuffers": "Copy Buffers",
        "tab.quickPaste": "Quick Paste",
        "tab.search": "Search",
        "tab.exclusions": "Exclusions",
        "tab.about": "About",

        // General section
        "general.showIconInMenuBar": "Show icon in menu bar",
        "general.runOnStartUp": "Start at login",
        "general.runOnStartUp.needsApproval": "macOS still needs your approval to start MacDitto at login.",
        "general.runOnStartUp.openSettings": "Open Login Items…",
        "general.language": "Language",
        "general.language.footer": "The language used in menus, windows and dialogs.",
        "section.history": "History",
        "general.limitNumberOfClips": "Limit number of clips",
        "general.maximumNumberOfClips": "Maximum number of clips: {0}",
        "general.expiredEntriesKept": "Expired entries kept: {0}",
        "section.behaviour": "Behaviour",
        "general.allowDuplicates": "Allow duplicate clips",
        "general.allowBackToBackDuplicates": "Allow back-to-back duplicates",
        "general.hideOnPaste": "Hide window after pasting",
        "general.hideOnDeactivate": "Hide window when deactivated",
        "general.promptWhenDeletingClips": "Prompt before deleting clips",
        "general.updateTimeOnPaste": "Update timestamp when pasted",
        "section.content": "Content",
        "general.drawThumbnail": "Show image thumbnails",
        "general.drawRTF": "Show rich text",
        "general.wrapDescriptionText": "Wrap long descriptions",
        "general.clearAllHistory": "Clear All Clipboard History",
        "general.clearAllHistory.confirm": "This will permanently remove every entry in the clipboard history. Continue?",

        // Keyboard section
        "keyboard.globalShortcuts": "Global Shortcuts",
        "keyboard.globalShortcuts.footer": "Click a shortcut and press the new key combination. Press Escape while recording to cancel.",
        "keyboard.openClipboard": "Open clipboard",
        "keyboard.showMainWindow": "Show main window",
        "keyboard.toggleFavorite": "Toggle favourite",
        "keyboard.restoreDefaults": "Restore Defaults",
        "keyboard.explanation": "Ditto's default shortcut is Ctrl+` on Windows. On macOS we use Cmd+Shift+V, which avoids conflicts with system shortcuts. Combinations that macOS reserves — such as Shift-⌘-5 for screenshots — are flagged so they cannot be selected.",
        "keyboard.twoKeySequence": "Two-Key Sequence",
        "keyboard.enableTwoKeySequence": "Enable two-key sequence",
        "keyboard.sequenceKeys": "Keys",
        "keyboard.sequenceTimeout": "Timeout",
        "keyboard.sequenceTimeoutValue": "{0} ms",
        "keyboard.twoKeySequence.footer": "Ditto can open the popup with two keys pressed in sequence, for example \"d,v\". The first key is never swallowed, so it keeps working in every other application — but a sequence built from a common letter can still be surprising, so it is off by default.",
        "section.permission": "Permission",
        "keyboard.permissionGranted": "Accessibility permission granted",
        "keyboard.permissionRequired": "Accessibility permission required",
        "keyboard.requestPermission": "Request Permission",
        "keyboard.permissionHint": "If the app is not listed under Accessibility in System Settings, click the button above and allow the prompt that appears.",

        // Quick paste section
        "quickPaste.layout": "Layout",
        "quickPaste.linesPerRow": "Lines per row: {0}",
        "quickPaste.width": "Width: {0}",
        "quickPaste.height": "Height: {0}",
        "quickPaste.positioning": "Positioning",
        "quickPaste.centerBelowCursor": "Centre below the cursor",
        "quickPaste.keepEntireWindowOnScreen": "Keep entire window on screen",
        "quickPaste.appearance": "Appearance",
        "quickPaste.enableTransparency": "Enable transparency",
        "quickPaste.transparency": "Transparency: {0}%",
        "quickPaste.alwaysOnTop": "Always on top",

        // Search section
        "search.section": "Search",
        "search.findAsYouType": "Find as you type",
        "search.maintainSearchView": "Maintain search view between openings",
        "search.matchAgainst": "Match against",
        "search.searchDescription": "Search description",
        "search.searchFullText": "Search full text",
        "search.method": "Method",
        "search.simpleTextSearch": "Simple text search",
        "search.regExTextSearch": "Regular expression search",
        "search.regexCaseInsensitive": "Case insensitive regex",

        // Copy buffers section
        "copyBuffers.explanation": "Buffers hold a selection captured from another application, separately from the clipboard history.",
        "copyBuffers.buffer": "Buffer {0}",
        "copyBuffers.empty": "Empty",
        "copyBuffers.captured": "Captured {0}",
        "copyBuffers.shortcuts": "Paste buffer 1–3: ⌥⌘1–3 · Copy selection to buffer 1–3: ⌥⇧⌘1–3",

        // Exclusions section
        "exclusions.explanation": "Clips copied by the applications and patterns listed here are not captured.",
        "exclusions.processNames": "Process names",
        "exclusions.processNames.placeholder": "e.g. 1Password, LastPass",
        "exclusions.patterns": "Regular expressions",
        "exclusions.patterns.placeholder": "e.g. ^https?://",
        "exclusions.appPlaceholder": "App (empty = any)",
        "exclusions.addRule": "Add Rule",

        // About section
        "about.name": "MacDitto",
        "about.tagline": "A clipboard manager for macOS, modelled on Ditto for Windows.",
        "about.localFirst": "Local first — no login, no cloud, no telemetry",
        "about.formats": "Stores text, rich text, HTML, images and files",
        "about.hotkey": "Global hotkey opens the history popup anywhere",
        "about.features": "Search, favourites, sticky clips and special paste",
        "about.version": "Version {0}",
        "about.basedOn": "Based on Ditto for Windows (sabrogden/Ditto, GPL-3.0).",
        "about.copyright": "Modelled on Ditto for Windows (sabrogden/Ditto, GPL-3.0).",

        // Main window
        "main.title": "MacDitto — Clipboard History",
        "main.history": "History",
        "main.allClips": "All Clips",
        "main.starred": "Starred",
        "main.sticky": "Sticky",
        "main.groups": "Groups",
        "main.noGroupsYet": "No groups yet",
        "main.newGroup": "New Group",
        "main.actions": "Actions",
        "main.deleteUnusedClips": "Delete Unused Clips",
        "main.deleteAll": "Delete All",
        "main.searchPlaceholder": "Search clipboard history",
        "main.noClips": "No Clips",
        "main.noClips.hint": "Copy something and it will appear here.",
        "main.renameGroup": "Rename Group",
        "main.name": "Name",
        "main.cancel": "Cancel",
        "main.rename": "Rename",
        "main.openGroup": "Open Group",
        "main.newSubGroup": "New Sub Group",
        "main.renameEllipsis": "Rename…",
        "main.deleteGroup": "Delete Group",
        "main.preferencesHelp": "Preferences",
        "main.pastedCount": "pasted ×{0}",
        "main.fromApp": "from {0}",

        // Context menu
        "menu.paste": "Paste",
        "menu.pasteAsPlainText": "Paste as Plain Text",
        "menu.filterOnSelectedClip": "Filter On Selected Clip",
        "menu.viewFullDescription": "View Full Description",
        "menu.editClip": "Edit Clip",
        "menu.removeStar": "Remove Star",
        "menu.addStar": "Add Star",
        "menu.deleteEntry": "Delete Entry",
        "menu.clip": "Clip",
        "menu.specialPaste": "Special Paste",
        "menu.plainTextOnly": "Plain Text Only",
        "menu.upperCase": "UPPER CASE",
        "menu.lowerCase": "lower case",
        "menu.capitalizeCase": "Capitalize Case",
        "menu.sentenceCase": "Sentence case",
        "menu.invertCase": "Invert Case",
        "menu.trimWhiteSpace": "Trim White Space",
        "menu.posixifyPaths": "Posixify/Paths",
        "menu.camelCase": "CamelCase",
        "menu.asciiTextOnly": "Ascii Text Only",
        "menu.removeLineFeeds": "Remove Line Feeds",
        "menu.pasteOneLineFeed": "Paste + One Line Feed",
        "menu.pasteTwoLineFeeds": "Paste + Two Line Feeds",
        "menu.pasteCurrentTime": "Paste + Current Time",
        "menu.typoglycemia": "Typoglycemia",
        "menu.slugify": "Slugify",
        "menu.pasteNewGuid": "Paste new Guid",
        "menu.pasteDontChangeOrder": "Paste, Don't Change Clip Order",
        "menu.clipOrder": "Clip Order",
        "menu.moveToTop": "Move To Top",
        "menu.moveUp": "Move Up",
        "menu.moveDown": "Move Down",
        "menu.moveToLast": "Move To Last",
        "menu.makeTopStickyClip": "Make Top Sticky Clip",
        "menu.makeLastStickyClip": "Make Last Sticky Clip",
        "menu.replaceTopStickyClip": "Replace Top Sticky Clip",
        "menu.removeStickySetting": "Remove Sticky Setting",
        "menu.quickProperties": "Quick Properties",
        "menu.neverAutoDelete": "Never Auto Delete",
        "menu.autoDelete": "Auto Delete",
        "menu.newGroup": "New Group",
        "menu.newGroupSelection": "New Group Selection",
        "menu.moveToGroup": "Move to Group",
        "menu.topLevel": "Top Level",
        "menu.groups": "Groups",
        "menu.selectLeftText": "Select Left Text",
        "menu.selectRightTextAndCompare": "Select Right Text And Compare Against Left",
        "menu.compare": "Compare",
        "menu.importExport": "Import/Export",
        "menu.exportToTextFile": "Export Clip(s) to Text File(s)",
        "menu.viewAsQRCode": "View as QRCode",
        "menu.exportToGoogleTranslate": "Export to Google Translate",
        "menu.exportToWebSearch": "Export to Web Search",

        // Clip descriptions
        "clip.imageSize": "Image {0} x {1}",
        "clip.copiedFile": "Copied File - ",
        "clip.copiedFiles": "Copied Files - ",

        // Content kinds
        "kind.text": "Text",
        "kind.richText": "Rich Text",
        "kind.html": "HTML",
        "kind.image": "Image",
        "kind.files": "Files",

        // Clip detail
        "detail.fullDescription": "Full Description",
        "detail.close": "Close",
        "detail.type": "Type: {0}",
        "detail.from": "From: {0}",
        "detail.copied": "Copied: {0}",
        "detail.editClip": "Edit Clip",
        "detail.cancel": "Cancel",
        "detail.save": "Save",
        "detail.wrapText": "Wrap text",

        // Compare view
        "compare.title": "Compare Clips",
        "compare.close": "Close",
        "compare.summary": "{0} added · {1} removed · {2} changed",
        "compare.copyDiff": "Copy Diff",

        // QR code view
        "qr.title": "QR Code",
        "qr.copyImage": "Copy Image",
        "qr.saveAsPNG": "Save as PNG…",

        // Quick paste popup
        "popup.search": "Search",
        "popup.favoritesOnly": "Favorites only",
        "popup.countOfTotal": "{0} of {1}",
        "popup.hint": "⏎ paste · ⌘↩ plain · ⎋ close",

        // Status menu
        "status.openClipboard": "Open Clipboard ({0})",
        "status.showMainWindow": "Show Main Window",
        "status.showFavoritesOnly": "Show Favorites Only",
        "status.copyBuffers": "Copy Buffers",
        "status.pasteBuffer": "Paste Buffer {0} — {1}",
        "status.copySelectionToBuffer": "Copy Selection to Buffer {0}",
        "status.permissionMissing": "⚠︎ Accessibility permission needed",
        "status.preferences": "Preferences…",
        "status.quit": "Quit MacDitto",

        // Alerts
        "alert.permission.title": "MacDitto needs Accessibility permission",
        "alert.permission.body": """
        Global shortcuts are captured with an event tap, which macOS only \
        allows for apps with Accessibility permission.

        Open System Settings › Privacy & Security › Accessibility, enable \
        MacDitto, then launch it again.

        Until then you can still open the clipboard history from the menu bar \
        icon.
        """,
        "alert.permission.openSettings": "Open System Settings",
        "alert.permission.later": "Later",
        "alert.running.title": "MacDitto is running",
        "alert.running.body": """
        MacDitto is already running in the menu bar. Use the menu bar icon to \
        open the clipboard history, or press the global shortcut.
        """,
        "alert.running.hint": "Press {0} anywhere to open your clipboard history.",
        "alert.running.ok": "OK",
        "alert.loginItem.title": "MacDitto could not change the login item",
        "alert.loginItem.notPermitted": """
        macOS would not let MacDitto add itself to the login items. This \
        usually means the app is not in the Applications folder, or that its \
        signature was rejected.

        Move MacDitto to /Applications and try again.
        """,
        "alert.loginItem.deniedByUser": """
        The login item was turned off in System Settings. Open Login Items \
        and switch MacDitto on to start it automatically.
        """,
        "alert.loginItem.invalidSignature": """
        macOS only accepts signed apps as login items, and the signature of \
        MacDitto was rejected. Reinstall the app and try again.
        """,
        "alert.loginItem.notFound": """
        There was no login item to change. Turn the option off and on again.
        """,
        "alert.loginItem.notAccepted": """
        macOS accepted the request but did not add MacDitto to the login \
        items. Make sure the app is in the Applications folder, then try \
        again.
        """,
        "alert.loginItem.unknown": """
        macOS refused to change the login item.
        """,
        "alert.loginItem.openSettings": "Open System Settings",
        "alert.loginItem.later": "Later",

        // System shortcut conflicts
        "conflict.screenshot": "Screenshot (Shift-⌘-5)",
        "conflict.screenshotToClipboard": "Screenshot to clipboard (Control-Shift-⌘-5)",
        "conflict.missionControl": "Mission Control (Control-↑)",
        "conflict.applicationWindows": "Application windows (Control-↓)",
        "conflict.spotlight": "Spotlight (⌘-Space)",
        "conflict.spotlightWindowSearch": "Spotlight window search (⌥-⌘-Space)",
        "conflict.changeInputSource": "Change the input source (Control-Space)",
        "conflict.systemPreferences": "System Preferences (⌥-⌘-,)",
        "conflict.keyboardShortcuts": "Keyboard shortcuts",
        "conflict.focusDock": "Move focus to the Dock (⌘-⇧-Delete)",
        "conflict.focusMenuBar": "Move focus to the menu bar (⌘-⇧-Escape)",
        "conflict.focusDockF3": "Move focus to the Dock (⌘-F3)",
        "conflict.focusToolbar": "Move focus to the window toolbar (⌥-⌘-T)",
        "conflict.forceQuit": "Force Quit (⌥-⌘-Esc)",
        "conflict.systemUses": "macOS already uses this for {0}",
        "conflict.alreadyAssigned": "Already assigned to {0}",

        // Hotkey recorder
        "hotkey.record": "Record",
        "hotkey.clear": "Clear",
        "hotkey.pressKeys": "Press keys…",
        "hotkey.noShortcut": "Not set",
    ]
}

import Foundation
import AppKit

/// Application settings, mirroring Ditto's `CGetSetOptions`.
///
/// Default values are taken from the upstream Ditto source (Options.cpp) so the
/// macOS build behaves the same way out of the box.
public final class Options: ObservableObject {

    public static let shared = Options()

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        registerDefaults()
    }

    private func registerDefaults() {
        defaults.register(defaults: [
            // --- General ---
            // Simplified Chinese is the default language of the app.
            "AppLanguage": Localization.Language.simplifiedChinese.rawValue,
            "MaxEntries": 500,
            "CheckForMaxEntries": false,
            "ExpiredEntries": 5,
            "AllowDuplicates": false,
            "AllowBackToBackDuplicates": false,
            "HideDittoOnPaste": true,
            "HideDittoOnDeactivate": true,
            "AutoHide": false,
            "ShowPersistent": false,
            "SendPasteMessageAfterSelection": true,
            "UpdateTimeOnPaste": true,
            "PromptWhenDeletingClips": true,
            "ShowAllClipsInMainList": true,
            "MoveClipsOnGlobal10": false,
            "RunOnStartUp": false,
            "ShowIconInMenuBar": true,
            "CopyGap": 150,
            "SaveClipDelay": 500,
            "ProcessDrawClipboardDelay": 100,
            "MaxClipSizeInBytes": 0,
            "DittoRestoreClipboardDelay": 200,
            "ShowStartupMessage": true,
            "AutoMaxDelay": 5,

            // --- Hotkeys ---
            // Ditto's default hotkey is Ctrl+` (704 = VK_OEM_3 with no
            // modifiers in the low byte encoding). On macOS we default to
            // Cmd+Shift+V which is a free global shortcut.
            "OpenClipboardShortcut": "cmd+shift+v",
            "ToggleFavoriteShortcut": "cmd+shift+f",
            "ShowMainWindowShortcut": "cmd+shift+m",
            "MoveSelectionUpShortcut": "ctrl+shift+up",
            "MoveSelectionDownShortcut": "ctrl+shift+down",
            "FirstTenHotKeysStart": 1,
            "FirstTenHotKeysFontSize": 5,
            "UseCtrlNumForFirstTenHotKeys": false,
            "SendPasteOnFirstTenHotKeys": true,
            "ShowTextForFirstTenHotKeys": true,
            "DoubleKeyStrokeTimeout": 350,
            // Ditto's default open shortcut is Ctrl+`. We also offer a
            // Ditto-style two-key sequence: press "d" then "v".
            //
            // The sequence is off by default. It starts with a plain letter
            // key, and even though that key is no longer swallowed, having
            // "d" start a timer makes the key feel special in other apps.
            "OpenClipboardSequenceEnabled": false,
            "OpenClipboardSequence": "d,v",

            // --- Popup ---
            "ShowQuickPastePosition": 1,   // at caret/cursor
            "QuickPasteCX": 300,
            "QuickPasteCY": 300,
            "LinesPerRow": 1,
            "CenterWindowBelowCursorOrCaret": true,
            "EnsureEntireWindowCanBeSeen": true,
            "ShowScrollBar": true,
            "UseModernScrollBar": true,
            "EnableTransparency": false,
            "TransparencyPercent": 10,
            "FindAsYouType": true,
            "MaintainSearchView": false,
            "RefreshViewAfterPasting": true,
            "MoveSelectionOnOpenHotkey": true,
            "ShowIfClipWasPasted": true,
            "DelayRenderLockout": 0,

            // --- Search ---
            "SearchDescription": true,
            "SearchFullText": false,
            "SearchQuickPaste": false,
            "SimpleTextSearch": false,
            "RegExTextSearch": false,
            "RegexCaseInsensitive": false,
            "WildcardSearch": false,

            // --- Content / formats ---
            "DrawThumbnail": true,
            "FastThumbnailMode": false,
            "DrawRTF": true,
            "SupportAllTypes": true,
            "CleanRTFBeforeDrawing": true,
            "DrawCopiedColorCode": false,
            "PreferUtf8ForCompare": true,
            "DescTextSize": 0,
            "AllwaysShowDescription": false,
            "DescShowLeadingWhiteSpace": false,
            "ShowGroupsInMainList": false,
            "PrompForNewGroupName": true,

            // --- Editing / misc ---
            "EditWordWrap": true,
            "EditorDefaultFontSize": 0,
            "DefaultPasteString": "^{VKEY86}",   // Ctrl+V
            "DefaultCopyString": "^{VKEY67}",    // Ctrl+C
            "DefaultCutString": "^{VKEY88}",     // Ctrl+X
            "MultiPasteSeparator": "[LF]",
            "MultiPasteReverse": false,
            "SaveMultiPaste": true,
            "HideTaskbarIconOnClose": false,
            "ShowInTaskBar": true,
            "AlwaysOnTop": false,
            "RememberDescPos": true,
            "SizeDescWindowToContent": false,
            "ScaleImagesToDescWindow": true,
            "WrapDescriptionText": true,
            "ToggleDescriptionWordWrap": true,
            "MouseClickHidesDescription": false,
            "MaxToolTipLines": 10,
            "MaxToolTipCharacters": 1000,
            "ToolTipTimeout": 500,
            "BalloonTimeout": 5000,
            "ErrorMsgPopupTimeout": 3000,
            "QRCodeBorderPixels": 4,
            "QRCodeUrl": "https://www.google.com/search?q=",
            "TranslateUrl": "https://translate.google.com/?sl=auto&tl=en&text=",
            "WebSearchUrl": "https://www.google.com/search?q=",
            "SlugifySeparator": "-",
            "IgnoreAnnoyingCFDIB": "",
            "CopyAppInclude": "",
            "CopyAppExclude": "",
            "CopyAppSeparator": ",",
            "TextEditorPath": "",
            "ImageEditorPath": "",
            "RTFEditorPath": "",
        ])
    }

    // MARK: - Typed accessors

    private func bool(_ key: String) -> Bool { defaults.bool(forKey: key) }
    private func int(_ key: String) -> Int { defaults.integer(forKey: key) }
    private func string(_ key: String) -> String { defaults.string(forKey: key) ?? "" }

    // General
    public var maxEntries: Int { get { int("MaxEntries") } set { defaults.set(newValue, forKey: "MaxEntries") } }
    public var checkForMaxEntries: Bool { get { bool("CheckForMaxEntries") } set { defaults.set(newValue, forKey: "CheckForMaxEntries") } }
    public var expiredEntries: Int { get { int("ExpiredEntries") } set { defaults.set(newValue, forKey: "ExpiredEntries") } }
    public var allowDuplicates: Bool { get { bool("AllowDuplicates") } set { defaults.set(newValue, forKey: "AllowDuplicates") } }
    public var allowBackToBackDuplicates: Bool { get { bool("AllowBackToBackDuplicates") } set { defaults.set(newValue, forKey: "AllowBackToBackDuplicates") } }
    public var hideOnPaste: Bool { get { bool("HideDittoOnPaste") } set { defaults.set(newValue, forKey: "HideDittoOnPaste") } }
    public var hideOnDeactivate: Bool { get { bool("HideDittoOnDeactivate") } set { defaults.set(newValue, forKey: "HideDittoOnDeactivate") } }
    public var autoHide: Bool { get { bool("AutoHide") } set { defaults.set(newValue, forKey: "AutoHide") } }
    public var showPersistent: Bool { get { bool("ShowPersistent") } set { defaults.set(newValue, forKey: "ShowPersistent") } }
    public var sendPasteMessageAfterSelection: Bool { get { bool("SendPasteMessageAfterSelection") } set { defaults.set(newValue, forKey: "SendPasteMessageAfterSelection") } }
    public var updateTimeOnPaste: Bool { get { bool("UpdateTimeOnPaste") } set { defaults.set(newValue, forKey: "UpdateTimeOnPaste") } }
    public var promptWhenDeletingClips: Bool { get { bool("PromptWhenDeletingClips") } set { defaults.set(newValue, forKey: "PromptWhenDeletingClips") } }
    public var showAllClipsInMainList: Bool { get { bool("ShowAllClipsInMainList") } set { defaults.set(newValue, forKey: "ShowAllClipsInMainList") } }
    public var moveClipsOnGlobal10: Bool { get { bool("MoveClipsOnGlobal10") } set { defaults.set(newValue, forKey: "MoveClipsOnGlobal10") } }
    public var runOnStartUp: Bool { get { bool("RunOnStartUp") } set { defaults.set(newValue, forKey: "RunOnStartUp") } }
    public var showIconInMenuBar: Bool { get { bool("ShowIconInMenuBar") } set { defaults.set(newValue, forKey: "ShowIconInMenuBar") } }
    public var copyGap: Int { get { int("CopyGap") } set { defaults.set(newValue, forKey: "CopyGap") } }
    public var saveClipDelay: Int { get { int("SaveClipDelay") } set { defaults.set(newValue, forKey: "SaveClipDelay") } }
    public var maxClipSizeInBytes: Int { get { int("MaxClipSizeInBytes") } set { defaults.set(newValue, forKey: "MaxClipSizeInBytes") } }
    public var autoMaxDelay: Int { get { int("AutoMaxDelay") } set { defaults.set(newValue, forKey: "AutoMaxDelay") } }
    public var showStartupMessage: Bool { get { bool("ShowStartupMessage") } set { defaults.set(newValue, forKey: "ShowStartupMessage") } }

    // Hotkeys
    public var openClipboardShortcut: String { get { string("OpenClipboardShortcut") } set { defaults.set(newValue, forKey: "OpenClipboardShortcut") } }
    public var toggleFavoriteShortcut: String { get { string("ToggleFavoriteShortcut") } set { defaults.set(newValue, forKey: "ToggleFavoriteShortcut") } }
    public var showMainWindowShortcut: String { get { string("ShowMainWindowShortcut") } set { defaults.set(newValue, forKey: "ShowMainWindowShortcut") } }

    /// The built-in defaults, so the user can restore them.
    public enum ShortcutDefaults {
        public static let openClipboard = "cmd+shift+v"
        public static let toggleFavorite = "cmd+shift+f"
        public static let showMainWindow = "cmd+shift+m"
    }
    public var firstTenHotKeysStart: Int { get { int("FirstTenHotKeysStart") } set { defaults.set(newValue, forKey: "FirstTenHotKeysStart") } }
    public var firstTenHotKeysFontSize: Int { get { int("FirstTenHotKeysFontSize") } set { defaults.set(newValue, forKey: "FirstTenHotKeysFontSize") } }
    public var useCtrlNumForFirstTenHotKeys: Bool { get { bool("UseCtrlNumForFirstTenHotKeys") } set { defaults.set(newValue, forKey: "UseCtrlNumForFirstTenHotKeys") } }
    public var sendPasteOnFirstTenHotKeys: Bool { get { bool("SendPasteOnFirstTenHotKeys") } set { defaults.set(newValue, forKey: "SendPasteOnFirstTenHotKeys") } }
    public var showTextForFirstTenHotKeys: Bool { get { bool("ShowTextForFirstTenHotKeys") } set { defaults.set(newValue, forKey: "ShowTextForFirstTenHotKeys") } }
    public var doubleKeyStrokeTimeout: Int { get { int("DoubleKeyStrokeTimeout") } set { defaults.set(newValue, forKey: "DoubleKeyStrokeTimeout") } }
    public var openClipboardSequence: String { get { string("OpenClipboardSequence") } set { defaults.set(newValue, forKey: "OpenClipboardSequence") } }
    public var openClipboardSequenceEnabled: Bool { get { bool("OpenClipboardSequenceEnabled") } set { defaults.set(newValue, forKey: "OpenClipboardSequenceEnabled") } }
    /// The language used in menus, windows and dialogs.
    public var appLanguage: String { get { string("AppLanguage") } set { defaults.set(newValue, forKey: "AppLanguage") } }
    /// Whether the app has already asked macOS for the Accessibility
    /// permission.
    public var hasRequestedAccessibility: Bool { get { bool("HasRequestedAccessibility") } set { defaults.set(newValue, forKey: "HasRequestedAccessibility") } }

    // Popup
    public var showQuickPastePosition: Int { get { int("ShowQuickPastePosition") } set { defaults.set(newValue, forKey: "ShowQuickPastePosition") } }
    public var quickPasteWidth: Int { get { int("QuickPasteCX") } set { defaults.set(newValue, forKey: "QuickPasteCX") } }
    public var quickPasteHeight: Int { get { int("QuickPasteCY") } set { defaults.set(newValue, forKey: "QuickPasteCY") } }
    public var linesPerRow: Int { get { int("LinesPerRow") } set { defaults.set(newValue, forKey: "LinesPerRow") } }
    public var centerWindowBelowCursorOrCaret: Bool { get { bool("CenterWindowBelowCursorOrCaret") } set { defaults.set(newValue, forKey: "CenterWindowBelowCursorOrCaret") } }
    public var ensureEntireWindowCanBeSeen: Bool { get { bool("EnsureEntireWindowCanBeSeen") } set { defaults.set(newValue, forKey: "EnsureEntireWindowCanBeSeen") } }
    public var showScrollBar: Bool { get { bool("ShowScrollBar") } set { defaults.set(newValue, forKey: "ShowScrollBar") } }
    public var enableTransparency: Bool { get { bool("EnableTransparency") } set { defaults.set(newValue, forKey: "EnableTransparency") } }
    public var transparencyPercent: Int { get { int("TransparencyPercent") } set { defaults.set(newValue, forKey: "TransparencyPercent") } }
    public var findAsYouType: Bool { get { bool("FindAsYouType") } set { defaults.set(newValue, forKey: "FindAsYouType") } }
    public var maintainSearchView: Bool { get { bool("MaintainSearchView") } set { defaults.set(newValue, forKey: "MaintainSearchView") } }
    public var refreshViewAfterPasting: Bool { get { bool("RefreshViewAfterPasting") } set { defaults.set(newValue, forKey: "RefreshViewAfterPasting") } }
    public var moveSelectionOnOpenHotkey: Bool { get { bool("MoveSelectionOnOpenHotkey") } set { defaults.set(newValue, forKey: "MoveSelectionOnOpenHotkey") } }
    public var showIfClipWasPasted: Bool { get { bool("ShowIfClipWasPasted") } set { defaults.set(newValue, forKey: "ShowIfClipWasPasted") } }

    // Search
    public var searchDescription: Bool { get { bool("SearchDescription") } set { defaults.set(newValue, forKey: "SearchDescription") } }
    public var searchFullText: Bool { get { bool("SearchFullText") } set { defaults.set(newValue, forKey: "SearchFullText") } }
    public var searchQuickPaste: Bool { get { bool("SearchQuickPaste") } set { defaults.set(newValue, forKey: "SearchQuickPaste") } }
    public var simpleTextSearch: Bool { get { bool("SimpleTextSearch") } set { defaults.set(newValue, forKey: "SimpleTextSearch") } }
    public var regExTextSearch: Bool { get { bool("RegExTextSearch") } set { defaults.set(newValue, forKey: "RegExTextSearch") } }
    public var regexCaseInsensitive: Bool { get { bool("RegexCaseInsensitive") } set { defaults.set(newValue, forKey: "RegexCaseInsensitive") } }
    public var wildcardSearch: Bool { get { bool("WildcardSearch") } set { defaults.set(newValue, forKey: "WildcardSearch") } }

    // Content
    public var drawThumbnail: Bool { get { bool("DrawThumbnail") } set { defaults.set(newValue, forKey: "DrawThumbnail") } }
    public var fastThumbnailMode: Bool { get { bool("FastThumbnailMode") } set { defaults.set(newValue, forKey: "FastThumbnailMode") } }
    public var drawRTF: Bool { get { bool("DrawRTF") } set { defaults.set(newValue, forKey: "DrawRTF") } }
    public var cleanRTFBeforeDrawing: Bool { get { bool("CleanRTFBeforeDrawing") } set { defaults.set(newValue, forKey: "CleanRTFBeforeDrawing") } }
    public var descShowLeadingWhiteSpace: Bool { get { bool("DescShowLeadingWhiteSpace") } set { defaults.set(newValue, forKey: "DescShowLeadingWhiteSpace") } }
    public var alwaysShowDescription: Bool { get { bool("AllwaysShowDescription") } set { defaults.set(newValue, forKey: "AllwaysShowDescription") } }
    public var showGroupsInMainList: Bool { get { bool("ShowGroupsInMainList") } set { defaults.set(newValue, forKey: "ShowGroupsInMainList") } }
    public var promptForNewGroupName: Bool { get { bool("PrompForNewGroupName") } set { defaults.set(newValue, forKey: "PrompForNewGroupName") } }
    public var copyAppInclude: String { get { string("CopyAppInclude") } set { defaults.set(newValue, forKey: "CopyAppInclude") } }
    public var copyAppExclude: String { get { string("CopyAppExclude") } set { defaults.set(newValue, forKey: "CopyAppExclude") } }
    public var copyAppSeparator: String { get { string("CopyAppSeparator") } set { defaults.set(defaults.string(forKey: "CopyAppSeparator") ?? ",", forKey: "CopyAppSeparator") } }

    // Editing
    public var editWordWrap: Bool { get { bool("EditWordWrap") } set { defaults.set(newValue, forKey: "EditWordWrap") } }
    public var defaultPasteString: String { get { string("DefaultPasteString") } set { defaults.set(newValue, forKey: "DefaultPasteString") } }
    public var defaultCopyString: String { get { string("DefaultCopyString") } set { defaults.set(newValue, forKey: "DefaultCopyString") } }
    public var defaultCutString: String { get { string("DefaultCutString") } set { defaults.set(newValue, forKey: "DefaultCutString") } }
    public var multiPasteSeparator: String { get { string("MultiPasteSeparator") } set { defaults.set(newValue, forKey: "MultiPasteSeparator") } }
    public var multiPasteReverse: Bool { get { bool("MultiPasteReverse") } set { defaults.set(newValue, forKey: "MultiPasteReverse") } }
    public var saveMultiPaste: Bool { get { bool("SaveMultiPaste") } set { defaults.set(newValue, forKey: "SaveMultiPaste") } }
    public var alwaysOnTop: Bool { get { bool("AlwaysOnTop") } set { defaults.set(newValue, forKey: "AlwaysOnTop") } }
    public var wrapDescriptionText: Bool { get { bool("WrapDescriptionText") } set { defaults.set(newValue, forKey: "WrapDescriptionText") } }
    public var toggleDescriptionWordWrap: Bool { get { bool("ToggleDescriptionWordWrap") } set { defaults.set(newValue, forKey: "ToggleDescriptionWordWrap") } }
    public var mouseClickHidesDescription: Bool { get { bool("MouseClickHidesDescription") } set { defaults.set(newValue, forKey: "MouseClickHidesDescription") } }
    public var maxToolTipLines: Int { get { int("MaxToolTipLines") } set { defaults.set(newValue, forKey: "MaxToolTipLines") } }
    public var maxToolTipCharacters: Int { get { int("MaxToolTipCharacters") } set { defaults.set(newValue, forKey: "MaxToolTipCharacters") } }
    public var qrCodeUrl: String { get { string("QRCodeUrl") } set { defaults.set(newValue, forKey: "QRCodeUrl") } }
    public var translateUrl: String { get { string("TranslateUrl") } set { defaults.set(newValue, forKey: "TranslateUrl") } }
    public var webSearchUrl: String { get { string("WebSearchUrl") } set { defaults.set(newValue, forKey: "WebSearchUrl") } }
    public var slugifySeparator: String { get { string("SlugifySeparator") } set { defaults.set(newValue, forKey: "SlugifySeparator") } }
    public var textEditorPath: String { get { string("TextEditorPath") } set { defaults.set(newValue, forKey: "TextEditorPath") } }
    public var imageEditorPath: String { get { string("ImageEditorPath") } set { defaults.set(newValue, forKey: "ImageEditorPath") } }
    public var rtfEditorPath: String { get { string("RTFEditorPath") } set { defaults.set(newValue, forKey: "RTFEditorPath") } }
}

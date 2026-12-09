import SwiftUI
import AppKit

/// The preferences window, mirroring Ditto's Options sheet.
///
/// Ditto groups its options into General, Keyboard, Quick Paste, Types, Copy
/// Buffers, Stats and Utilities tabs; we present the equivalent settings.
struct PreferencesView: View {
    @ObservedObject var options: Options
    @ObservedObject var store: ClipStore
    @ObservedObject var exclusionRules: ExclusionRules
    @ObservedObject var copyBuffers: CopyBuffer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        LocalizedView {
            TabView {
                GeneralSettings(options: options, store: store)
                    .tabItem { Label(L("tab.general"), systemImage: "gearshape") }

                HotKeySettings(options: options)
                    .tabItem { Label(L("tab.keyboard"), systemImage: "keyboard") }

                CopyBufferSettings(buffers: copyBuffers)
                    .tabItem { Label(L("tab.copyBuffers"), systemImage: "tray.full.fill") }

                PopupSettings(options: options)
                    .tabItem { Label(L("tab.quickPaste"), systemImage: "rectangle.on.rectangle") }

                SearchSettings(options: options)
                    .tabItem { Label(L("tab.search"), systemImage: "magnifyingglass") }

                ExclusionSettings(rules: exclusionRules)
                    .tabItem { Label(L("tab.exclusions"), systemImage: "hand.raised.fill") }

                AboutView()
                    .tabItem { Label(L("tab.about"), systemImage: "info.circle") }
            }
            .frame(width: 560, height: 420)
        }
    }
}

// MARK: - General

struct GeneralSettings: View {
    @ObservedObject var options: Options
    @ObservedObject var store: ClipStore
    @ObservedObject private var loginItems = LoginItemManager.shared

    var body: some View {
        Form {
            Section {
                Toggle(L("general.showIconInMenuBar"), isOn: $options.showIconInMenuBar)
                Toggle(L("general.runOnStartUp"), isOn: loginItemBinding)
            } footer: {
                if loginItems.needsApproval {
                    HStack {
                        Text(L("general.runOnStartUp.needsApproval"))
                        Spacer()
                        Button(L("general.runOnStartUp.openSettings")) {
                            loginItems.openSystemSettings()
                        }
                    }
                }
            }

            Section {
                HStack {
                    Text(L("general.language"))
                    Spacer()
                    Picker("", selection: languageBinding) {
                        ForEach(Localization.Language.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
            } footer: {
                Text(L("general.language.footer"))
            }

            Section(L("section.history")) {
                Toggle(L("general.limitNumberOfClips"), isOn: $options.checkForMaxEntries)
                Stepper(L("general.maximumNumberOfClips", options.maxEntries),
                        value: $options.maxEntries, in: 10...10000, step: 10)
                    .disabled(!options.checkForMaxEntries)

                Stepper(L("general.expiredEntriesKept", options.expiredEntries),
                        value: $options.expiredEntries, in: 0...100)
            }

            Section(L("section.behaviour")) {
                Toggle(L("general.allowDuplicates"), isOn: $options.allowDuplicates)
                Toggle(L("general.allowBackToBackDuplicates"), isOn: $options.allowDuplicates)
                    .disabled(!options.allowDuplicates)
                Toggle(L("general.hideOnPaste"), isOn: $options.hideOnPaste)
                Toggle(L("general.hideOnDeactivate"), isOn: $options.hideOnDeactivate)
                Toggle(L("general.promptWhenDeletingClips"), isOn: $options.promptWhenDeletingClips)
                Toggle(L("general.updateTimeOnPaste"), isOn: $options.updateTimeOnPaste)
            }

            Section(L("section.content")) {
                Toggle(L("general.drawThumbnail"), isOn: $options.drawThumbnail)
                Toggle(L("general.drawRTF"), isOn: $options.drawRTF)
                Toggle(L("general.wrapDescriptionText"), isOn: $options.wrapDescriptionText)
            }

            Section {
                Button(L("general.clearAllHistory"), role: .destructive) {
                    if options.promptWhenDeletingClips {
                        let alert = NSAlert()
                        alert.messageText = L("general.clearAllHistory.confirm")
                        alert.addButton(withTitle: L("detail.cancel"))
                        alert.addButton(withTitle: L("general.clearAllHistory"))
                        if alert.runModal() == .alertSecondButtonReturn {
                            store.deleteAll()
                        }
                    } else {
                        store.deleteAll()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    /// Binds the language picker to the shared language setting.
    private var languageBinding: Binding<Localization.Language> {
        Binding(
            get: { Localization.current },
            set: { Localization.setLanguage($0) }
        )
    }

    /// Binds the "Start at login" toggle to the real login item.
    ///
    /// The toggle shows what macOS has actually recorded, not what the
    /// preference says, so the user is never told that the app starts at
    /// login when it does not.
    private var loginItemBinding: Binding<Bool> {
        Binding(
            get: { loginItems.isEnabled },
            set: { newValue in
                if loginItems.setEnabled(newValue) {
                    options.runOnStartUp = newValue
                } else {
                    // The change was refused. The toggle reads the state
                    // macOS reports, so it snaps back on its own; the alert
                    // explains why, instead of the setting silently doing
                    // nothing.
                    loginItems.presentFailure()
                }
            }
        )
    }
}

// MARK: - Hotkeys

struct HotKeySettings: View {
    @ObservedObject var options: Options

    /// Set when the user changes a shortcut, so the app can re-register it.
    @State private var needsReload = false
    @State private var conflictMessage: String?

    var body: some View {
        Form {
            Section {
                ShortcutField(
                    shortcut: $options.openClipboardShortcut,
                    title: L("keyboard.openClipboard"),
                    onConflict: { _, message in conflictMessage = message }
                )
                ShortcutField(
                    shortcut: $options.showMainWindowShortcut,
                    title: L("keyboard.showMainWindow"),
                    onConflict: { _, message in conflictMessage = message }
                )
                ShortcutField(
                    shortcut: $options.toggleFavoriteShortcut,
                    title: L("keyboard.toggleFavorite"),
                    onConflict: { _, message in conflictMessage = message }
                )
            } header: {
                Text(L("keyboard.globalShortcuts"))
            } footer: {
                Text(L("keyboard.globalShortcuts.footer"))
            }

            Section {
                if let conflictMessage {
                    Label(conflictMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                }

                Button(L("keyboard.restoreDefaults")) {
                    options.openClipboardShortcut = Options.ShortcutDefaults.openClipboard
                    options.toggleFavoriteShortcut = Options.ShortcutDefaults.toggleFavorite
                    options.showMainWindowShortcut = Options.ShortcutDefaults.showMainWindow
                    conflictMessage = nil
                    needsReload = true
                }
            }

            Section {
                Text(L("keyboard.explanation"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle(L("keyboard.enableTwoKeySequence"), isOn: $options.openClipboardSequenceEnabled)
                    .font(.system(size: 12))

                if options.openClipboardSequenceEnabled {
                    HStack {
                        Text(L("keyboard.sequenceKeys"))
                        Spacer()
                        TextField("d,v", text: $options.openClipboardSequence)
                            .font(.system(.body, design: .monospaced))
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                    }
                    .font(.system(size: 12))

                    HStack {
                        Text(L("keyboard.sequenceTimeout"))
                        Spacer()
                        Text(L("keyboard.sequenceTimeoutValue", options.doubleKeyStrokeTimeout))
                            .foregroundStyle(.secondary)
                        Stepper("", value: $options.doubleKeyStrokeTimeout, in: 100...2000, step: 50)
                            .labelsHidden()
                    }
                    .font(.system(size: 12))
                }
            } header: {
                Text(L("keyboard.twoKeySequence"))
            } footer: {
                Text(L("keyboard.twoKeySequence.footer"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section(L("section.permission")) {
                // The event tap is the dependable signal; AXIsProcessTrusted()
                // can be inherited from a trusted parent process.
                if AppDelegate.shared?.hotKeysAreWorking == true {
                    Label(L("keyboard.permissionGranted"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Label(L("keyboard.permissionRequired"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Button(L("keyboard.requestPermission")) {
                        GlobalHotKeyManager.requestAccessibilityPermission()
                    }
                    Text(L("keyboard.permissionHint"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .onChange(of: options.openClipboardShortcut) { _ in needsReload = true }
        .onChange(of: options.showMainWindowShortcut) { _ in needsReload = true }
        .onChange(of: options.toggleFavoriteShortcut) { _ in needsReload = true }
        .onChange(of: options.openClipboardSequenceEnabled) { _ in needsReload = true }
        .onChange(of: options.openClipboardSequence) { _ in needsReload = true }
        .onChange(of: options.doubleKeyStrokeTimeout) { _ in needsReload = true }
        .onChange(of: needsReload) { reload in
            guard reload else { return }
            needsReload = false
            AppDelegate.shared?.reloadShortcuts()
        }
    }
}

// MARK: - Popup

struct PopupSettings: View {
    @ObservedObject var options: Options

    var body: some View {
        Form {
            Section(L("quickPaste.layout")) {
                Stepper(L("quickPaste.linesPerRow", options.linesPerRow),
                        value: $options.linesPerRow, in: 1...4)
                Stepper(L("quickPaste.width", options.quickPasteWidth),
                        value: $options.quickPasteWidth, in: 200...1200, step: 20)
                Stepper(L("quickPaste.height", options.quickPasteHeight),
                        value: $options.quickPasteHeight, in: 150...1000, step: 20)
            }

            Section(L("quickPaste.positioning")) {
                Toggle(L("quickPaste.centerBelowCursor"), isOn: $options.centerWindowBelowCursorOrCaret)
                Toggle(L("quickPaste.keepEntireWindowOnScreen"), isOn: $options.ensureEntireWindowCanBeSeen)
            }

            Section(L("quickPaste.appearance")) {
                Toggle(L("quickPaste.enableTransparency"), isOn: $options.enableTransparency)
                Slider(
                    value: Binding(
                        get: { Double(options.transparencyPercent) },
                        set: { options.transparencyPercent = Int($0) }
                    ),
                    in: 5...40,
                    step: 5
                ) {
                    Text(L("quickPaste.transparency", options.transparencyPercent))
                }
                .disabled(!options.enableTransparency)
                Toggle(L("quickPaste.alwaysOnTop"), isOn: $options.alwaysOnTop)
            }

            Section(L("search.section")) {
                Toggle(L("search.findAsYouType"), isOn: $options.findAsYouType)
                Toggle(L("search.maintainSearchView"), isOn: $options.maintainSearchView)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Search

struct SearchSettings: View {
    @ObservedObject var options: Options

    var body: some View {
        Form {
            Section(L("search.matchAgainst")) {
                Toggle(L("search.searchDescription"), isOn: $options.searchDescription)
                Toggle(L("search.searchFullText"), isOn: $options.searchFullText)
            }

            Section(L("search.method")) {
                Toggle(L("search.simpleTextSearch"), isOn: $options.simpleTextSearch)
                Toggle(L("search.regExTextSearch"), isOn: $options.regExTextSearch)
                Toggle(L("search.regexCaseInsensitive"), isOn: $options.regexCaseInsensitive)
                    .disabled(!options.regExTextSearch)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Copy Buffers

/// Ditto's "Copy Buffers".
///
/// Each of the three buffers holds the last selection captured from another
/// application, separately from the main clipboard history.
struct CopyBufferSettings: View {
    @ObservedObject var buffers: CopyBuffer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("copyBuffers.explanation"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)

            List {
                ForEach(buffers.buffers) { buffer in
                    HStack(spacing: 10) {
                        Text(L("copyBuffers.buffer", buffer.id))
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 70, alignment: .leading)

                        if buffer.isEmpty {
                            Text(L("copyBuffers.empty"))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        } else {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(buffer.displayText)
                                    .font(.system(size: 11))
                                    .lineLimit(2)
                                if let date = buffer.capturedAt {
                                    Text(L("copyBuffers.captured", date.formatted(date: .abbreviated, time: .shortened)))
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }

                        Spacer()
                    }
                    .padding(.vertical, 3)
                }
            }

            Divider()

            HStack {
                Text(L("copyBuffers.shortcuts"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(8)
        }
    }
}

// MARK: - Exclusions
/// Ditto's "Exclude clips by Regular Expressions".
///
/// Each rule pairs a regular expression with an optional process name. When
/// copied text matches the regex — and the copying app matches the process
/// name — the clip is not saved. This is Ditto's mechanism for keeping
/// sensitive content such as passwords out of the clipboard history.
struct ExclusionSettings: View {
    @ObservedObject var rules: ExclusionRules

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("exclusions.explanation"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)

            List {
                ForEach($rules.rules) { $rule in
                    HStack(spacing: 8) {
                        Toggle("", isOn: $rule.isEnabled)
                            .labelsHidden()
                            .toggleStyle(.checkbox)

                        TextField(L("exclusions.patterns.placeholder"), text: $rule.pattern)
                            .textFieldStyle(.roundedBorder)

                        TextField(L("exclusions.appPlaceholder"), text: $rule.processName)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 160)

                        Button {
                            rules.rules.removeAll { $0.id == rule.id }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 2)
                }
            }

            Divider()

            HStack {
                Button {
                    rules.rules.append(ExclusionRule(pattern: "", processName: ""))
                } label: {
                    Label(L("exclusions.addRule"), systemImage: "plus")
                }
                Spacer()
            }
            .padding(8)
        }
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("about.name"))
                .font(.system(size: 22, weight: .semibold))
            Text(L("about.tagline"))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Label(L("about.localFirst"), systemImage: "lock.shield")
                Label(L("about.formats"), systemImage: "doc.on.clipboard")
                Label(L("about.hotkey"), systemImage: "bolt")
                Label(L("about.features"), systemImage: "wand.and.stars")
            }
            .font(.system(size: 12))

            Spacer()

            Text(L("about.version", appVersion))
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)

            Text(L("about.basedOn"))
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }

    /// The app version, read from the bundle.
    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return version
    }
}

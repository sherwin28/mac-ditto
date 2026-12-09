import SwiftUI
import AppKit

/// The application delegate.
///
/// Owns the long-lived objects — options, store, clipboard monitor, hotkey
/// manager — and hosts the menu bar item plus the popup window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    /// The running delegate, so views can reach it.
    static weak var shared: AppDelegate?

    let options = Options.shared
    let store = ClipStore(options: Options.shared)
    let pasteEngine = PasteEngine()
    let hotKeys = GlobalHotKeyManager()
    let carbonHotKeys = CarbonHotKeyManager()
    let shortcutTrigger = ShortcutTrigger()
    let monitor = ClipboardMonitor()
    let exclusionRules = ExclusionRules()
    let copyBuffers = CopyBuffer()

    private var statusItem: NSStatusItem?
    private var popupWindow: PopupWindowController?
    private var mainWindowController: MainWindowController?
    private var preferencesWindowController: PreferencesWindowController?
    private var commandChannel: CommandChannel?

    /// Polls for the Accessibility permission while it is still missing.
    private var permissionWatchdog: Task<Void, Never>?

    /// Whether this is the first time the app has been launched.
    private var isFirstRun = false

    /// Whether the global shortcuts actually work.
    ///
    /// The signal is the event tap itself: macOS refuses to create one for
    /// an app without the Accessibility permission. `AXIsProcessTrusted()`
    /// cannot be used, because it is inherited from a trusted parent process
    /// and so reports `true` for an app that macOS would not deliver any
    /// events to.
    var hotKeysAreWorking: Bool {
        hotKeys.shortcutsWork
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self

        // Command channel used for scripting and automated testing.
        setupCommandChannel()

        // Rebuild the menu bar when the user switches language.
        NotificationCenter.default.addObserver(
            forName: .languageDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshStatusMenu()
            self?.refreshWindowTitles()
        }

        // Menu bar icon.
        setupStatusItem()

        // The popup closes when the user moves on to another application.
        //
        // The panel never takes the focus away from the application the user
        // is working in, so the activation of another app is what tells us
        // that the popup is not wanted any more.
        NotificationCenter.default.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            // Our own windows do not close the popup.
            guard app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
            // A paste activates the application the clip was pasted into —
            // that must not close the popup either.
            guard app.bundleIdentifier != self.pasteEngine.lastPasteTarget?.bundleIdentifier else { return }
            self.closePopup()
        }

        // Start capturing clipboard changes.
        monitor.onCopy = { [weak self] payload in
            guard let self else { return }

            // Ditto's per-app include/exclude lists.
            if !self.isAllowedApp(payload.sourceApp) { return }

            // Ditto's "Exclude clips by Regular Expressions" — this is how
            // sensitive content such as passwords is kept out of the history.
            if let text = payload.text,
               self.exclusionRules.shouldExclude(text: text, appName: payload.sourceApp) {
                NSLog("[MacDitto] clip excluded by rule from %@", payload.sourceApp ?? "?")
                return
            }

            self.store.add(
                kind: payload.kind,
                text: payload.text,
                richText: payload.richText,
                html: payload.html,
                imageData: payload.imageData,
                fileURLs: payload.fileURLs,
                sourceApp: payload.sourceApp
            )
        }
        monitor.start()

        // Global hotkeys.
        setupHotKeys()

        // Accessibility permission is required for the global hotkey tap.
        //
        // `AXIsProcessTrusted()` cannot be trusted to answer the question:
        // it is inherited from a trusted parent process, so an app launched
        // from a terminal that is itself trusted reports `true` even though
        // macOS would not deliver any events to its event tap. The event tap
        // itself is the dependable signal — macOS refuses to create one for
        // an app without the permission.
        isFirstRun = !options.hasRequestedAccessibility
        requestAccessibilityOnFirstRun()
        verifyHotKeyPermission()

        // Keep the "Start at login" option in step with what macOS has
        // actually recorded.
        reconcileLoginItem()

        // The app must come up quietly. Every window belongs to the app and is
        // only opened when the user asks for it, so an app that macOS
        // started at login puts nothing on the screen.
    }

    /// Repairs the "Start at login" registration when it has gone missing.
    ///
    /// macOS drops the login item whenever the app bundle is replaced — a
    /// rebuild, a reinstall, a move — so the preference alone is not enough
    /// to make the app start at login. When the user asked for the app to
    /// start at login and macOS does not have the record, it is put back.
    private func reconcileLoginItem() {
        let manager = LoginItemManager.shared
        manager.refresh()

        // A build of the app that lives outside the Applications folder must
        // not take the login item over: the record would then point at a
        // folder that is emptied by the next build, and the app the user
        // actually installed would no longer start at login.
        guard AppDelegate.isInstalledApplication else {
            NSLog("[MacDitto] not running from the Applications folder, leaving the login item alone")
            return
        }

        if options.runOnStartUp && !manager.isRegistered {
            NSLog("[MacDitto] the login item is missing, registering it again")
            if manager.setEnabled(true) {
                NSLog("[MacDitto] the login item is registered")
            } else {
                NSLog("[MacDitto] the login item could not be registered: %@",
                      manager.lastError?.message ?? "unknown reason")
            }
        } else {
            // The system is the source of truth: the user may have changed
            // the setting in System Settings without telling the app.
            options.runOnStartUp = manager.isRegistered
        }
    }

    /// Whether the app runs from a place the user keeps it.
    ///
    /// Only such a build may register itself as a login item.
    static var isInstalledApplication: Bool {
        let bundle = Bundle.main.bundleURL.path
        return bundle.hasPrefix("/Applications/")
            || bundle.hasPrefix(NSHomeDirectory() + "/Applications/")
    }

    /// Checks whether the global shortcuts actually work, and helps the user
    /// fix it when they do not.
    private func verifyHotKeyPermission() {
        // The tap is created while the shortcuts are registered, so the
        // check runs shortly after launch.
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard let self else { return }

            if self.hotKeys.shortcutsWork {
                NSLog("[MacDitto] event tap works: the global shortcuts are active")
                return
            }

            NSLog("[MacDitto] event tap does not work: Accessibility permission is missing")

            // Ask macOS to show the prompt. This is what puts the app into
            // the Accessibility list in System Settings, so the user has to
            // be able to switch it on there.
            GlobalHotKeyManager.requestAccessibilityPermission()

            // The explanatory alert is shown on the first run only. Later on,
            // the status menu carries a warning instead, so the app does not
            // interrupt every launch.
            if self.isFirstRun {
                self.showPermissionAlert()
            }
            self.refreshStatusMenu()
            self.startPermissionWatchdog()
        }
    }

    /// Asks macOS for the Accessibility permission the first time the app
    /// runs.
    ///
    /// The request is what places MacDitto in the Accessibility list in
    /// System Settings — an app that never asks never shows up there, so the
    /// user has no way of granting the permission by hand.
    ///
    /// `AXIsProcessTrusted()` cannot be used to decide whether to ask: it is
    /// inherited from a trusted parent process and so reports `true` even for
    /// an app that macOS would not grant the permission to. Asking is
    /// harmless when the app is already trusted, because macOS does not show
    /// the prompt then.
    private func requestAccessibilityOnFirstRun() {
        guard !options.hasRequestedAccessibility else { return }
        options.hasRequestedAccessibility = true
        GlobalHotKeyManager.requestAccessibilityPermission()
    }

    /// Watches for the Accessibility permission being granted.
    ///
    /// The user grants the permission in System Settings, which usually means
    /// the app is not running at that moment. Rather than requiring a
    /// restart, the app polls until the tap starts working and then reports
    /// it.
    private func startPermissionWatchdog() {
        permissionWatchdog?.cancel()
        permissionWatchdog = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }

                guard let self else { return }

                // The tap cannot be created while the permission is
                // missing, so it is enough to try again.
                if self.hotKeys.start() && self.hotKeys.shortcutsWork {
                    NSLog("[MacDitto] accessibility granted, the global shortcuts now work")
                    self.permissionWatchdog = nil
                    self.refreshStatusMenu()
                    return
                }
            }
        }
    }

    /// Explains how to grant the Accessibility permission, which is required
    /// for the global shortcuts to work.
    @objc private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = L("alert.permission.title")
        alert.informativeText = L("alert.permission.body")
        alert.addButton(withTitle: L("alert.permission.openSettings"))
        alert.addButton(withTitle: L("alert.permission.later"))

        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.save()
        monitor.stop()
        hotKeys.stop()
    }

    // MARK: - Command channel

    /// Listens on a local Unix socket so the app can be driven from scripts
    /// and tests (mirroring Ditto's support for command-line control).
    private func setupCommandChannel() {
        let socketPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("macditto.sock").path

        let channel = CommandChannel(path: socketPath)
        channel.onCommand = { [weak self] command in
            Task { @MainActor in self?.handleCommand(command) }
        }
        commandChannel = channel
        channel.start()
    }

    private func handleCommand(_ command: String) -> Void {
        NSLog("[MacDitto] command: \(command)")

        // Commands may carry arguments (e.g. "newgroup Work"), so match on
        // the verb and keep the rest for the individual cases.
        let parts = command.split(separator: " ").map(String.init)
        let verb = parts.first ?? command

        switch verb {
        case "popup", "show":
            openPopup()
        case "hide":
            closePopup()
        case "toggle":
            togglePopup()
        case "mainwindow":
            showMainWindow()
        case "quit":
            quit()
        case "newgroup":
            // Create a group, optionally nested: "newgroup Name" or
            // "newgroup Name parentName".
            guard parts.count > 1 else { return }
            let name = parts[1]
            var parentID: UUID?
            if parts.count > 2 {
                parentID = store.groups.first { $0.name == parts[2] }?.id
            }
            let group = store.createGroup(name: name, parentID: parentID)
            NSLog("[MacDitto] created group \(group.name)")
        case "entergroup":
            guard parts.count > 1,
                  let group = store.groups.first(where: { $0.name == parts[1] }) else { return }
            store.enterGroup(group)
            NSLog("[MacDitto] entered group \(group.name)")
        case "moveclip":
            // "moveclip <clipIndex> <groupName>"
            guard parts.count > 2,
                  let index = Int(parts[1]),
                  index < store.clips.count else { return }
            let group = store.groups.first { $0.name == parts[2] }
            store.move(store.clips[index], toGroup: group?.id)
            NSLog("[MacDitto] moved clip \(index) to \(parts[2])")
        case "shortcuts":
            // Report the shortcuts that are currently registered.
            var summary = ""
            for (id, registration) in hotKeys.registrations where !id.hasPrefix("copyBuffer") {
                summary += "\(id)=\(registration.hotKey.displayString)(\(registration.hotKey.description)) "
            }
            NSLog("[MacDitto] shortcuts: \(summary)")
            try? summary.write(toFile: CommandChannel.statusPath, atomically: true, encoding: .utf8)
        case "setshortcut":
            // "setshortcut <id> <shortcut>" — used to verify that a changed
            // shortcut takes effect immediately.
            guard parts.count > 2 else { return }
            let id = parts[1]
            let value = parts[2]
            switch id {
            case ShortcutID.openClipboard: options.openClipboardShortcut = value
            case ShortcutID.showMainWindow: options.showMainWindowShortcut = value
            case ShortcutID.toggleFavorite: options.toggleFavoriteShortcut = value
            default: return
            }
            reloadShortcuts()
            NSLog("[MacDitto] shortcut \(id) set to \(value)")
        case "status":
            let count = store.clips.count
            var summary = "clips=\(count) visible=\(popupWindow?.isVisible ?? false)"
            // The event tap is the dependable signal: macOS refuses to
            // create one without the Accessibility permission.
            summary += " tap=\(hotKeys.isRunning ? "running" : "stopped")"
            summary += " shortcuts=\(hotKeys.shortcutsWork ? "working" : "not-working")"
            summary += " loginItem=\(LoginItemManager.shared.status.displayName)"
            if let error = store.lastError {
                summary += " saveError=\(error)"
            }
            NSLog("[MacDitto] status: \(summary)")
            try? summary.write(toFile: CommandChannel.statusPath, atomically: true, encoding: .utf8)
        case "loginitem":
            // "loginitem [on|off]" — report or change the login item, so the
            // setting can be checked without opening the preferences.
            let manager = LoginItemManager.shared
            manager.refresh()

            if parts.count > 1 {
                let wanted = parts[1].lowercased()
                if wanted == "on" || wanted == "off" {
                    let enabled = wanted == "on"
                    // The same rule as the automatic repair: only the app in
                    // the Applications folder may become the login item.
                    if enabled && !AppDelegate.isInstalledApplication {
                        NSLog("[MacDitto] not running from the Applications folder, leaving the login item alone")
                    } else if manager.setEnabled(enabled) {
                        options.runOnStartUp = enabled
                        NSLog("[MacDitto] login item turned \(wanted)")
                    } else {
                        NSLog("[MacDitto] login item could not be turned \(wanted): %@",
                              manager.lastError?.message ?? "unknown reason")
                    }
                    manager.refresh()
                }
            }

            let summary = "loginItem=\(manager.status.displayName) registered=\(manager.isRegistered) enabled=\(manager.isEnabled)"
            NSLog("[MacDitto] \(summary)")
            try? summary.write(toFile: CommandChannel.statusPath, atomically: true, encoding: .utf8)
        case "paste":
            // Paste the newest clip (or a specific index) to verify the
            // end-to-end paste flow.
            let index = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
            guard index < store.clips.count else {
                NSLog("[MacDitto] paste: index \(index) out of range")
                return
            }
            let clip = store.clips[index]
            pasteEngine.paste(clip)
            monitor.ignoreCurrentChange()
            // The used clip moves to the front of the history, the same way
            // it does when the user picks an entry in the popup.
            store.markPasted(clip, moveToTop: true)
            NSLog("[MacDitto] pasted clip \(index): \(clip.description)")
        case "pastetext":
            // Write a clip's text to the pasteboard without sending a
            // keystroke, for verifying the pasteboard payload.
            let index = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
            guard index < store.clips.count else { return }
            let clip = store.clips[index]
            pasteEngine.write(clip.primaryPayload, fallbackText: clip.plainText)
            monitor.ignoreCurrentChange()
            NSLog("[MacDitto] wrote clip \(index) to pasteboard")
        default:
            break
        }
    }

    // MARK: - Capture filters

    /// Ditto's `CopyAppInclude` / `CopyAppExclude` options: a comma-separated
    /// list of app names. When the include list is non-empty only those apps
    /// are captured; the exclude list always wins.
    private func isAllowedApp(_ appName: String?) -> Bool {
        let separator = options.copyAppSeparator.isEmpty ? "," : options.copyAppSeparator

        func appList(_ raw: String) -> [String] {
            raw.components(separatedBy: separator)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }

        let included = appList(options.copyAppInclude)
        let excluded = appList(options.copyAppExclude)

        if let appName {
            if excluded.contains(where: { appName.localizedCaseInsensitiveContains($0) }) {
                return false
            }
        }

        if !included.isEmpty {
            guard let appName else { return false }
            return included.contains(where: { appName.localizedCaseInsensitiveContains($0) })
        }

        return true
    }

    // MARK: - Status item

    private func setupStatusItem() {
        guard options.showIconInMenuBar else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = MenuBarIcon.image()
        item.button?.image?.accessibilityDescription = "MacDitto"

        item.menu = buildStatusMenu()
        statusItem = item
    }

    private func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()

        // Warn when the global shortcuts cannot work, so the problem is
        // visible without the user having to open the preferences.
        if hotKeysAreWorking == false {
            let warning = NSMenuItem(title: L("status.permissionMissing"),
                                     action: #selector(showPermissionAlert),
                                     keyEquivalent: "")
            warning.target = self
            menu.addItem(warning)
            menu.addItem(.separator())
        }

        menu.addItem(withTitle: L("status.openClipboard", options.openClipboardShortcut.displayShortcut),
                    action: #selector(showPopup),
                    keyEquivalent: "").target = self

        menu.addItem(withTitle: L("status.showMainWindow"),
                    action: #selector(showMainWindow),
                    keyEquivalent: "").target = self

        menu.addItem(.separator())

        let favoriteItem = NSMenuItem(title: L("status.showFavoritesOnly"), action: #selector(toggleFavorites), keyEquivalent: "")
        favoriteItem.target = self
        menu.addItem(favoriteItem)

        // Ditto's copy buffers.
        let bufferMenu = NSMenu(title: L("status.copyBuffers"))
        for index in 1...CopyBuffer.maxBuffers {
            let buffer = copyBuffers.buffers[index - 1]
            let pasteItem = NSMenuItem(
                title: L("status.pasteBuffer", index, buffer.displayText),
                action: #selector(pasteCopyBufferFromMenu(_:)),
                keyEquivalent: ""
            )
            pasteItem.target = self
            pasteItem.tag = index
            pasteItem.isEnabled = !buffer.isEmpty
            bufferMenu.addItem(pasteItem)

            let copyItem = NSMenuItem(
                title: L("status.copySelectionToBuffer", index),
                action: #selector(fillCopyBufferFromMenu(_:)),
                keyEquivalent: ""
            )
            copyItem.target = self
            copyItem.tag = index
            bufferMenu.addItem(copyItem)
        }
        let bufferMenuItem = NSMenuItem(title: L("status.copyBuffers"), action: nil, keyEquivalent: "")
        bufferMenuItem.submenu = bufferMenu
        menu.addItem(bufferMenuItem)

        menu.addItem(.separator())

        let prefsItem = NSMenuItem(title: L("status.preferences"), action: #selector(showPreferences), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        menu.addItem(withTitle: L("status.quit"), action: #selector(quit), keyEquivalent: "q").target = self

        return menu
    }

    @objc private func pasteCopyBufferFromMenu(_ sender: NSMenuItem) {
        pasteCopyBuffer(sender.tag)
    }

    @objc private func fillCopyBufferFromMenu(_ sender: NSMenuItem) {
        fillCopyBuffer(sender.tag)
    }

    @objc private func toggleFavorites() {
        // Handled by the popup view; toggled via the status item for parity
        // with Ditto's "Show Starred Clips".
        popupWindow?.toggleFavoritesOnly()
    }

    // MARK: - Hotkeys

    /// The shortcut identifiers the app registers.
    enum ShortcutID {
        static let openClipboard = "openClipboard"
        static let showMainWindow = "showMainWindow"
        static let toggleFavorite = "toggleFavorite"
        static let copyBufferPaste = "copyBufferPaste"
        static let copyBufferCopy = "copyBufferCopy"
    }

    private func setupHotKeys() {
        registerAppShortcuts()
        registerCopyBufferShortcuts()
        registerDoubleKeySequence()
    }

    /// Registers the optional Ditto-style two-key sequence, e.g. "d,v".
    ///
    /// The first key of the sequence is only used to start the timer; it is
    /// never swallowed, so it keeps working normally in every application.
    private func registerDoubleKeySequence() {
        hotKeys.doubleKeySequences.timeout = TimeInterval(options.doubleKeyStrokeTimeout) / 1000.0
        hotKeys.doubleKeySequences.unregister(id: "openClipboardSequence")

        guard options.openClipboardSequenceEnabled else { return }
        guard let sequence = parseDoubleKeySequence(options.openClipboardSequence) else {
            NSLog("[MacDitto] could not parse two-key sequence: \(options.openClipboardSequence)")
            return
        }
        hotKeys.doubleKeySequences.register(
            id: "openClipboardSequence",
            first: sequence.first,
            second: sequence.second
        ) {
            Task { @MainActor in self.togglePopup() }
        }
    }

    /// Registers the shortcuts the user can configure.
    private func registerAppShortcuts() {
        registerShortcut(
            id: ShortcutID.openClipboard,
            hotKey: HotKey(description: options.openClipboardShortcut)
                ?? HotKey(keyCode: 9, modifiers: [.command, .shift])
        ) {
            self.togglePopup()
        }

        registerShortcut(
            id: ShortcutID.showMainWindow,
            hotKey: HotKey(description: options.showMainWindowShortcut)
                ?? HotKey(keyCode: 46, modifiers: [.command, .shift])
        ) {
            self.showMainWindow()
        }

        registerShortcut(
            id: ShortcutID.toggleFavorite,
            hotKey: HotKey(description: options.toggleFavoriteShortcut)
                ?? HotKey(keyCode: 3, modifiers: [.command, .shift])
        ) {
            self.popupWindow?.toggleFavoriteOnSelection()
        }
    }

    /// Registers a shortcut with both the event tap and the Carbon hot key.
    ///
    /// The event tap is what makes the shortcut work in ordinary
    /// applications. The Carbon hot key covers the case the tap cannot
    /// see: while a password field has the focus, macOS switches to secure
    /// input mode and hides every key event from the event taps, so the
    /// shortcut would simply never arrive. The window server still delivers
    /// a Carbon hot key, so the shortcut keeps working there.
    ///
    /// Both mechanisms report the same press to `shortcutTrigger`, which
    /// lets only one of them through.
    private func registerShortcut(
        id: String,
        hotKey: HotKey,
        action: @escaping @MainActor () -> Void
    ) {
        let trigger = shortcutTrigger
        let fire: () -> Void = {
            trigger.fire(id: id) {
                Task { @MainActor in action() }
            }
        }

        hotKeys.register(id: id, hotKey: hotKey, handler: fire)
        carbonHotKeys.register(id: id, hotKey: hotKey, handler: fire)
    }

    private func registerCopyBufferShortcuts() {
        for index in 1...CopyBuffer.maxBuffers {
            registerShortcut(
                id: "\(ShortcutID.copyBufferPaste)\(index)",
                hotKey: HotKey(keyCode: UInt16(18 + index), modifiers: [.command, .option])
            ) {
                self.pasteCopyBuffer(index)
            }
            registerShortcut(
                id: "\(ShortcutID.copyBufferCopy)\(index)",
                hotKey: HotKey(keyCode: UInt16(18 + index), modifiers: [.command, .option, .shift])
            ) {
                self.fillCopyBuffer(index)
            }
        }
    }

    /// Re-applies the shortcuts after the user changes them, so a new
    /// combination takes effect without restarting the app.
    func reloadShortcuts() {
        registerAppShortcuts()
        registerCopyBufferShortcuts()
        registerDoubleKeySequence()
        refreshStatusMenu()
    }

    /// Rebuilds the status bar menu so it shows the current shortcut.
    private func refreshStatusMenu() {
        statusItem?.menu = buildStatusMenu()
    }

    /// Updates the titles of the open windows after a language change.
    private func refreshWindowTitles() {
        mainWindowController?.window?.title = L("main.title")
    }

    /// Fills a copy buffer with the current selection of the frontmost app.
    private func fillCopyBuffer(_ index: Int) {
        pasteEngine.captureCurrentTarget()
        copyBuffers.fill(index: index) { [weak self] in
            self?.pasteEngine.sendCopy()
        }
    }

    /// Writes a copy buffer to the pasteboard and pastes it.
    private func pasteCopyBuffer(_ index: Int) {
        copyBuffers.paste(index: index)
        pasteEngine.sendPaste(to: pasteEngine.currentTarget)
    }

    // MARK: - Popup

    @objc func showPopup() {
        togglePopup()
    }

    func togglePopup() {
        if let popup = popupWindow, popup.isVisible {
            closePopup()
        } else {
            openPopup()
        }
    }

    func openPopup() {
        NSLog("[MacDitto] openPopup called")
        // Remember which app the user was in, so the paste goes back there.
        pasteEngine.captureCurrentTarget()

        let controller = popupWindow ?? makePopup()
        popupWindow = controller
        controller.show()
        NSLog("[MacDitto] popup shown, visible=\(controller.isVisible)")
    }

    func closePopup() {
        popupWindow?.hide()
    }

    private func makePopup() -> PopupWindowController {
        PopupWindowController(
            store: store,
            options: options,
            hotKeys: hotKeys,
            onPaste: { [weak self] clip, pasteOptions in
                guard let self else { return }
                self.performPaste(clip, pasteOptions: pasteOptions)
                if self.options.hideOnPaste {
                    self.closePopup()
                }
            },
            onDismiss: { [weak self] in
                self?.closePopup()
            }
        )
    }

    /// Runs the paste flow for a clip the user picked.
    ///
    /// The clip is written to the pasteboard and sent to the target app, and
    /// it moves to the front of the history — so the list reads "most
    /// recently used first". "Paste, Don't Change Clip Order" keeps it
    /// where it is.
    private func performPaste(_ clip: Clip, pasteOptions: PasteOptions) {
        pasteEngine.paste(clip, plainText: pasteOptions.plainTextOnly)
        // Our own write to the pasteboard must not be captured again —
        // otherwise the pasted clip is duplicated and it jumps to the top of
        // the history.
        monitor.ignoreCurrentChange()
        store.markPasted(clip, moveToTop: !pasteOptions.keepOrder)
    }

    /// Remembers the app the user is working in, so that a paste can be
    /// delivered to it later.
    ///
    /// MacDitto itself is skipped: when the app is already the frontmost one
    /// the previously captured target is kept.
    private func capturePasteTarget() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        guard frontmost?.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        pasteEngine.captureCurrentTarget()
    }

    // MARK: - Main window

    @objc func showMainWindow() {
        if mainWindowController == nil {
            mainWindowController = MainWindowController(store: store, options: options)
            mainWindowController?.onPaste = { [weak self] clip, pasteOptions in
                self?.performPaste(clip, pasteOptions: pasteOptions)
            }
        }
        // Remember the app the user was working in, so that a paste from the
        // main window goes back there.
        capturePasteTarget()
        mainWindowController?.showWindow(self)
        mainWindowController?.window?.makeKeyAndOrderFront(self)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func showPreferences() {
        if preferencesWindowController == nil {
            preferencesWindowController = PreferencesWindowController(
                options: options,
                store: store,
                exclusionRules: exclusionRules,
                copyBuffers: copyBuffers
            )
        }
        preferencesWindowController?.showWindow(self)
    }

    /// Builds the app's main menu.
    ///
    /// The app has no Dock icon, so the menu is never shown — but its key
    /// equivalents are live: ⌘, opens the preferences and ⌘Q quits the app.
    static func makeMainMenu() -> NSMenu {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L("status.preferences"),
                        action: #selector(AppDelegate.showPreferences),
                        keyEquivalent: ",").target = nil
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("status.quit"),
                        action: #selector(AppDelegate.quit),
                        keyEquivalent: "q").target = nil
        appMenuItem.submenu = appMenu

        return mainMenu
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }
}

extension String {
    /// Convenience for showing a shortcut in the menu bar title.
    var displayShortcut: String {
        HotKey(description: self)?.displayString ?? self
    }
}

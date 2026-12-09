import SwiftUI
import AppKit

/// The preferences window.
///
/// The app owns this window itself rather than using SwiftUI's `Settings`
/// scene, and that is deliberate. SwiftUI opens the window of a `Settings`
/// scene by itself whenever the app starts, and macOS restores it at login —
/// so a menu bar app that started itself would put a window on the screen
/// without being asked. Owning the window means it is only ever on screen
/// when the user asked for it.
///
/// The window is also marked as not restorable, so macOS never brings it
/// back on its own.
final class PreferencesWindowController: NSObject, NSWindowDelegate {

    private let options: Options
    private let store: ClipStore
    private let exclusionRules: ExclusionRules
    private let copyBuffers: CopyBuffer

    private var window: NSWindow?

    init(options: Options,
         store: ClipStore,
         exclusionRules: ExclusionRules,
         copyBuffers: CopyBuffer) {
        self.options = options
        self.store = store
        self.exclusionRules = exclusionRules
        self.copyBuffers = copyBuffers
        super.init()
    }

    /// Shows the preferences, bringing the window to the front.
    func showWindow(_ sender: Any?) {
        let window = self.window ?? makeWindow()
        self.window = window

        window.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeWindow() -> NSWindow {
        let view = PreferencesView(
            options: options,
            store: store,
            exclusionRules: exclusionRules,
            copyBuffers: copyBuffers
        )
        let hosting = NSHostingController(rootView: view)

        let window = NSWindow(contentViewController: hosting)
        window.title = L("status.preferences")
        window.setContentSize(NSSize(width: 560, height: 420))
        window.center()
        window.delegate = self
        window.isReleasedWhenClosed = false
        // The preferences are opened from the menu bar icon; macOS must not
        // bring them back by itself.
        window.isRestorable = false
        return window
    }
}

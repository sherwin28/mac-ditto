import AppKit

/// The entry point of MacDitto.
///
/// The app is a menu bar app: every window belongs to the app delegate,
/// which creates it when the user asks for it. SwiftUI is used for the
/// contents of the windows, but not for the app's life cycle — SwiftUI's
/// `Settings` scene in particular opens its window by itself when the app
/// starts, which would put a window on the screen at every login.
///
/// A main menu is set up so that the usual shortcuts keep working: ⌘, opens
/// the preferences and ⌘Q quits the app. The menu is not shown — the app
/// has no Dock icon — but its key equivalents are live.

let application = NSApplication.shared

// The delegate is held in a global so that it outlives the assignment to
// `NSApplication.delegate`, which is a weak reference.
let delegate = MainActor.assumeIsolated { AppDelegate() }
application.delegate = delegate
MainActor.assumeIsolated {
    application.mainMenu = AppDelegate.makeMainMenu()
}

application.run()

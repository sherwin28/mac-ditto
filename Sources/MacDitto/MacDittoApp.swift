import SwiftUI
import AppKit

@main
struct MacDittoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // The app is menu-bar only; all windows are managed by the
        // AppDelegate (popup panel + main history window).
        Settings {
            PreferencesView(
                options: Options.shared,
                store: ClipStore(options: Options.shared),
                exclusionRules: ExclusionRules(),
                copyBuffers: CopyBuffer()
            )
        }
    }
}

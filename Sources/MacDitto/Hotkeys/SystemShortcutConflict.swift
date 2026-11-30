import Foundation
import AppKit

/// Detects combinations that macOS reserves for system functions.
///
/// The global hotkey is captured with a `CGEventTap`, so a shortcut that the
/// system already uses (screenshot, Mission Control, Spotlight, and so on)
/// will either never reach the app or will break that system feature. We
/// check against the known list so the user is told before they pick one.
public enum SystemShortcutConflict {

    /// A shortcut macOS reserves.
    public struct Reserved {
        public let hotKey: HotKey
        /// A key into the localisation tables naming the conflicting feature.
        public let featureKey: String

        public init(hotKey: HotKey, featureKey: String) {
            self.hotKey = hotKey
            self.featureKey = featureKey
        }

        /// The translated name of the reserved feature.
        public var feature: String { L(featureKey) }
    }

    /// The system shortcuts that commonly clash with a clipboard manager.
    ///
    /// The list covers the default macOS bindings that use ⌘⇧ or ⌃
    /// combinations, which are the ones users reach for.
    public static let reserved: [Reserved] = [
        // Screenshots
        Reserved(hotKey: HotKey(keyCode: 23, modifiers: [.command, .shift]), featureKey: "conflict.screenshot"),
        Reserved(hotKey: HotKey(keyCode: 23, modifiers: [.command, .shift, .control]), featureKey: "conflict.screenshotToClipboard"),

        // Mission Control and Launchpad
        Reserved(hotKey: HotKey(keyCode: 126, modifiers: [.control]), featureKey: "conflict.missionControl"),
        Reserved(hotKey: HotKey(keyCode: 125, modifiers: [.control]), featureKey: "conflict.applicationWindows"),

        // Spotlight and search
        Reserved(hotKey: HotKey(keyCode: 49, modifiers: [.command]), featureKey: "conflict.spotlight"),
        Reserved(hotKey: HotKey(keyCode: 49, modifiers: [.command, .option]), featureKey: "conflict.spotlightWindowSearch"),
        Reserved(hotKey: HotKey(keyCode: 49, modifiers: [.control]), featureKey: "conflict.changeInputSource"),

        // Accessibility and system
        Reserved(hotKey: HotKey(keyCode: 24, modifiers: [.command, .option]), featureKey: "conflict.systemPreferences"),
        Reserved(hotKey: HotKey(keyCode: 29, modifiers: [.command, .shift, .option]), featureKey: "conflict.keyboardShortcuts"),
        Reserved(hotKey: HotKey(keyCode: 51, modifiers: [.command, .shift]), featureKey: "conflict.focusDock"),
        Reserved(hotKey: HotKey(keyCode: 53, modifiers: [.command, .shift]), featureKey: "conflict.focusMenuBar"),

        // Window management
        Reserved(hotKey: HotKey(keyCode: 105, modifiers: [.command]), featureKey: "conflict.focusDockF3"),
        Reserved(hotKey: HotKey(keyCode: 48, modifiers: [.command, .option]), featureKey: "conflict.focusToolbar"),

        // Force quit
        Reserved(hotKey: HotKey(keyCode: 53, modifiers: [.command, .option]), featureKey: "conflict.forceQuit"),
    ]

    /// Returns the system feature that uses this combination, if any.
    public static func describe(for hotKey: HotKey) -> String? {
        for entry in reserved where entry.hotKey == hotKey {
            return entry.feature
        }
        return nil
    }

    /// Checks whether a combination conflicts with a system shortcut or with
    /// another shortcut the app has already registered.
    public static func conflict(
        for hotKey: HotKey,
        existing: [String: HotKey],
        excluding identifier: String
    ) -> String? {
        // A system shortcut takes priority.
        if let feature = describe(for: hotKey) {
            return L("conflict.systemUses", feature)
        }

        // The app's own shortcuts must be unique.
        for (id, existingHotKey) in existing where id != identifier {
            if existingHotKey == hotKey {
                return L("conflict.alreadyAssigned", id)
            }
        }

        return nil
    }
}

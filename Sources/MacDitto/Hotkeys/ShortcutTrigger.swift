import Foundation

/// Runs a shortcut action at most once per key press.
///
/// The same shortcut is watched by two mechanisms: the event tap in
/// `GlobalHotKeyManager` and the Carbon hot key in
/// `CarbonHotKeyManager`. Normally only one of them sees the press — the
/// tap swallows the key before the window server can turn it into a hot
/// key event — but when secure input mode is on the tap sees nothing and
/// the Carbon hot key is the only one left. There is a window in which
/// both see the same press, and running the action twice would be visible:
/// the popup would open and immediately close again.
///
/// The de-duplication is therefore per shortcut, and only for presses that
/// follow each other closely enough to be the same one.
final class ShortcutTrigger {

    /// How long two presses of the same shortcut have to be apart to count
    /// as two separate presses.
    ///
    /// The window server delivers the tap event and the hot key event of
    /// one press within the same run loop cycle, so they are only
    /// milliseconds apart. A person pressing the same shortcut twice is
    /// slower than that by orders of magnitude.
    private static let samePressWindow: TimeInterval = 0.2

    private var lastFired: [String: Date] = [:]
    private let lock = NSLock()

    /// Runs `action` unless the same shortcut has just fired.
    func fire(id: String, _ action: () -> Void) {
        let now = Date()

        lock.lock()
        let isRepeat = lastFired[id].map {
            now.timeIntervalSince($0) < ShortcutTrigger.samePressWindow
        } ?? false
        if !isRepeat { lastFired[id] = now }
        lock.unlock()

        guard !isRepeat else { return }
        action()
    }
}

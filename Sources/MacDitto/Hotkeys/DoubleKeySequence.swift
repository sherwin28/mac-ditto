import Foundation
import AppKit

/// Implements Ditto's two-key shortcut sequences.
///
/// Ditto lets you bind a command to a *pair* of keys pressed in sequence
/// (for example `d` then `d` then `v` — or more simply, any two-key
/// combination). The upstream implementation lives in `src/Accels.cpp`: the
/// first key starts a timer (`m_doubleKeyStrokeTimeout`, default 350 ms) and
/// the second key must arrive before it expires.
///
/// This type tracks the pending first key and reports completed sequences.
public final class DoubleKeySequence {

    /// A registered two-key sequence.
    public struct Sequence {
        public let id: String
        public let first: UInt16
        public let second: UInt16
        public let handler: () -> Void

        public init(id: String, first: UInt16, second: UInt16, handler: @escaping () -> Void) {
            self.id = id
            self.first = first
            self.second = second
            self.handler = handler
        }
    }

    private var sequences: [String: Sequence] = [:]
    private var pendingFirstKey: UInt16?
    private var pendingFirstTick: Date?
    private var pendingSequenceID: String?

    /// The maximum time between the two key presses.
    public var timeout: TimeInterval

    /// Called when a sequence times out (the first key is discarded).
    public var onTimeout: (() -> Void)?

    public init(timeout: TimeInterval = 0.35) {
        self.timeout = timeout
    }

    public func register(id: String, first: UInt16, second: UInt16, handler: @escaping () -> Void) {
        sequences[id] = Sequence(id: id, first: first, second: second, handler: handler)
    }

    public func unregister(id: String) {
        sequences.removeValue(forKey: id)
        if pendingSequenceID == id {
            reset()
        }
    }

    /// Handles a key press.
    ///
    /// - Returns: `true` when the key was consumed by a sequence.
    ///
    /// Only the *completing* key is consumed. The first key of a sequence is
    /// merely remembered so the second one can be recognised; it is always
    /// passed on to the rest of the system. Swallowing it would make the key
    /// unusable everywhere else — with the default `"d,v"` sequence that would
    /// mean the `d` key stops working in every other application.
    @discardableResult
    public func handle(keyCode: UInt16) -> Bool {
        let now = Date()

        // If a first key is pending and still within the timeout window.
        if let first = pendingFirstKey, let tick = pendingFirstTick {
            if now.timeIntervalSince(tick) < timeout {
                // Does this complete the pending sequence?
                if let sequence = sequences.values.first(where: {
                    $0.first == first && $0.second == keyCode
                }) {
                    reset()
                    sequence.handler()
                    return true
                }

                // Not a completion: the pending key stands down, but this key
                // may itself begin a new sequence.
                reset()
                beginIfNeeded(keyCode, now: now)
                return false
            } else {
                // Timed out.
                reset()
                onTimeout?()
            }
        }

        beginIfNeeded(keyCode, now: now)
        return false
    }

    /// Starts tracking a sequence when the key is the first key of one.
    ///
    /// The key itself is never consumed.
    private func beginIfNeeded(_ keyCode: UInt16, now: Date) {
        guard let sequence = sequences.values.first(where: { $0.first == keyCode }) else {
            return
        }
        pendingFirstKey = keyCode
        pendingFirstTick = now
        pendingSequenceID = sequence.id
    }

    private func reset() {
        pendingFirstKey = nil
        pendingFirstTick = nil
        pendingSequenceID = nil
    }

    /// Whether a first key is currently waiting for its second key.
    public var isPending: Bool {
        pendingFirstKey != nil
    }
}

/// Parses a textual two-key sequence such as `"d,d"` or `"cmd+d,v"`.
public func parseDoubleKeySequence(
    _ description: String
) -> (first: UInt16, second: UInt16)? {
    let parts = description
        .split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }

    guard parts.count == 2 else { return nil }

    // Strip any modifiers, keeping just the key code.
    func keyCodeOnly(_ part: String) -> UInt16? {
        let withoutMods = part
            .replacingOccurrences(of: "cmd+", with: "")
            .replacingOccurrences(of: "command+", with: "")
            .replacingOccurrences(of: "ctrl+", with: "")
            .replacingOccurrences(of: "control+", with: "")
            .replacingOccurrences(of: "alt+", with: "")
            .replacingOccurrences(of: "option+", with: "")
            .replacingOccurrences(of: "shift+", with: "")
            .lowercased()
        return HotKey.keyCode(for: withoutMods)
    }

    guard let first = keyCodeOnly(parts[0]), let second = keyCodeOnly(parts[1]) else {
        return nil
    }
    return (first, second)
}

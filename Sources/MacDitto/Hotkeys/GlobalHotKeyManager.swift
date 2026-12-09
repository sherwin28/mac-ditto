import Foundation
import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics

/// A global hotkey definition parsed from a textual shortcut such as
/// `cmd+shift+v`.
public struct HotKey: Equatable {
    public var keyCode: UInt16
    public var modifiers: NSEvent.ModifierFlags

    public init(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Parses a shortcut description such as `"cmd+shift+v"`, `"ctrl+alt+f1"`.
    public init?(description: String) {
        let parts = description
            .lowercased()
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        guard let keyPart = parts.last else { return nil }

        var mods: NSEvent.ModifierFlags = []
        for mod in parts.dropLast() {
            switch mod {
            case "cmd", "command", "super": mods.insert(.command)
            case "ctrl", "control": mods.insert(.control)
            case "alt", "option": mods.insert(.option)
            case "shift": mods.insert(.shift)
            case "fn": mods.insert(.function)
            default: return nil
            }
        }

        guard let code = HotKey.keyCode(for: keyPart) else { return nil }
        self.keyCode = code
        self.modifiers = mods
    }

    /// Virtual key codes for the printable ASCII range.
    ///
    /// These are the macOS ANSI virtual key codes (`kVK_ANSI_*` from the
    /// Carbon headers). They are *not* sequential: `v` is 9, `f` is 3 and
    /// `m` is 46, while the number row starts at 18. Getting these wrong
    /// makes a shortcut fire on the wrong key.
    private static let asciiMap: [String: UInt16] = {
        var map: [String: UInt16] = [:]

        // Letters.
        let letters: [Character: UInt16] = [
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7,
            "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15,
            "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37,
            "j": 38, "k": 40, "n": 45, "m": 46
        ]
        for (ch, code) in letters { map[String(ch)] = code }

        // Number row.
        let digits: [Character: UInt16] = [
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
            "9": 25, "7": 26, "8": 28, "0": 29
        ]
        for (ch, code) in digits { map[String(ch)] = code }

        map["space"] = 49
        map["return"] = 36
        map["enter"] = 36
        map["tab"] = 48
        map["escape"] = 53
        map["esc"] = 53
        map["backspace"] = 51
        map["delete"] = 117
        map["forwarddelete"] = 117
        map["left"] = 123
        map["right"] = 124
        map["down"] = 125
        map["up"] = 126
        map["home"] = 115
        map["end"] = 119
        map["pageup"] = 116
        map["pagedown"] = 121
        map["help"] = 114
        map["`"] = 50
        map["-"] = 27
        map["="] = 24
        map["["] = 33
        map["]"] = 30
        map["\\"] = 42
        map[";"] = 41
        map["'"] = 39
        map[","] = 43
        map["."] = 47
        map["/"] = 44

        // Function keys. These are not sequential either.
        let functionKeys: [Int: UInt16] = [
            1: 122, 2: 120, 3: 99, 4: 118, 5: 96, 6: 97, 7: 98, 8: 100,
            9: 101, 10: 109, 11: 103, 12: 111, 13: 105, 14: 107, 15: 113,
            16: 106, 17: 64, 18: 79, 19: 80, 20: 90
        ]
        for (number, code) in functionKeys { map["f\(number)"] = code }

        return map
    }()

    static func keyCode(for name: String) -> UInt16? {
        if let code = asciiMap[name] { return code }
        // Support a single unicode character directly.
        if name.count == 1 {
            let scalar = name.unicodeScalars.first!
            // Map via the ANSI keyboard layout for latin characters.
            switch scalar.value {
            case 0x61...0x7A: return UInt16(scalar.value - 0x61)   // a-z
            case 0x41...0x5A: return UInt16(scalar.value - 0x41)   // A-Z
            case 0x31...0x39: return UInt16(scalar.value - 0x31 + 18)  // 1-9
            case 0x30: return 29                                    // 0
            default: break
            }
        }
        return nil
    }

    /// The key code of a key, using the *current* keyboard layout so the
    /// recorded shortcut matches what the user actually pressed.
    static func keyCode(forCharacters characters: String, fallback: UInt16) -> UInt16 {
        if let code = keyCode(for: characters.lowercased()) { return code }
        return fallback
    }

    /// Human readable representation, e.g. `"⌘⇧V"`.
    public var displayString: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        s += HotKey.keyName(for: keyCode)
        return s
    }

    /// The canonical textual form used to persist the shortcut, e.g.
    /// `"cmd+shift+v"`. Round-trips through `init?(description:)`.
    public var description: String {
        var parts: [String] = []
        // The order matches the built-in defaults so the stored value stays
        // readable and stable across round-trips.
        if modifiers.contains(.command) { parts.append("cmd") }
        if modifiers.contains(.control) { parts.append("ctrl") }
        if modifiers.contains(.option) { parts.append("alt") }
        if modifiers.contains(.shift) { parts.append("shift") }
        parts.append(HotKey.storedName(for: keyCode))
        return parts.joined(separator: "+")
    }

    /// The name used when persisting a key code.
    static func storedName(for code: UInt16) -> String {
        reverseMap[code] ?? "key\(code)"
    }

    /// The equivalent modifier mask for the Carbon hot key API.
    ///
    /// Carbon uses its own bit values for the modifiers and knows nothing
    /// about the lock keys, so only the four modifiers that can be part of
    /// a shortcut are translated.
    static func carbonModifiers(for modifiers: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if modifiers.contains(.command) { mask |= UInt32(cmdKey) }
        if modifiers.contains(.shift) { mask |= UInt32(shiftKey) }
        if modifiers.contains(.option) { mask |= UInt32(optionKey) }
        if modifiers.contains(.control) { mask |= UInt32(controlKey) }
        return mask
    }

    /// A reverse lookup from key code to a canonical name.
    ///
    /// Built once from the ASCII table. Where several names share a key code
    /// (`esc`/`escape`, `enter`/`return`) the canonical one wins, and letters
    /// and digits are preferred over punctuation so the value stays readable.
    private static let reverseMap: [UInt16: String] = {
        var map: [UInt16: String] = [:]

        // Letters and digits first — they are the preferred names.
        for (name, code) in asciiMap
        where name.count == 1 && name.rangeOfCharacter(from: .letters) != nil
            || (name.count == 1 && name.rangeOfCharacter(from: .decimalDigits) != nil) {
            if map[code] == nil { map[code] = name }
        }

        // Then single-character punctuation such as the backquote.
        for (name, code) in asciiMap
        where name.count == 1 && name.rangeOfCharacter(from: .letters) == nil
            && name.rangeOfCharacter(from: .decimalDigits) == nil {
            if map[code] == nil { map[code] = name }
        }

        // Then the named keys.
        let preferredNames = [
            "space", "return", "tab", "escape", "backspace", "delete",
            "left", "right", "down", "up", "home", "end", "pageup", "pagedown"
        ]
        for name in preferredNames {
            if let code = asciiMap[name] { map[code] = name }
        }

        // Then the function keys.
        for i in 1...20 {
            if let code = asciiMap["f\(i)"] { map[code] = "f\(i)" }
        }

        return map
    }()

    static func keyName(for code: UInt16) -> String {
        if let name = reverseMap[code] {
            return name.count == 1 ? name.uppercased() : name.uppercased()
        }
        return "?"
    }
}

/// Manages global hotkeys via a `CGEventTap`.
///
/// macOS does not expose a global hotkey registration API to non-privileged
/// apps, so we tap the event stream and match key events ourselves.
public final class GlobalHotKeyManager {

    public struct Registration {
        public let id: String
        public var hotKey: HotKey
        public let handler: () -> Void
    }

    /// The registered shortcuts, keyed by identifier.
    private(set) var registrations: [String: Registration] = [:]
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var localMonitor: Any?

    /// Key codes whose key-down was swallowed by the tap.
    ///
    /// The matching key-up has to be swallowed as well, otherwise the rest of
    /// the system believes the key is still held down.
    private var swallowedKeys: Set<UInt16> = []

    /// Set when creating the event tap failed, which means the app does not
    /// have the Accessibility permission.
    private var tapCreationFailed = false

    /// Whether the system disabled the event tap.
    ///
    /// macOS creates the tap even for an app without Accessibility
    /// permission, but immediately disables it and never delivers events.
    /// This flag is the only reliable way to tell that the shortcuts will
    /// not work, because `AXIsProcessTrusted()` can be inherited from a
    /// trusted parent process and so reports `true` for an app that is in
    /// fact untrusted.
    public private(set) var tapWasDisabled = false

    /// Ditto-style two-key shortcut sequences.
    public let doubleKeySequences = DoubleKeySequence()

    /// A closure that gets a chance to handle the key events that did not
    /// match a global shortcut.
    ///
    /// The clipboard popup uses it: the popup is an accessory panel that
    /// never takes the focus away from the application the user is working
    /// in, so its keyboard can only be read from the tap. Returning true
    /// means the event was consumed and must not reach the rest of the
    /// system.
    ///
    /// The closure is called on the main thread.
    public var keyInterceptor: (@MainActor (CGEvent) -> Bool)?

    public init() {}

    public var isRunning: Bool { eventTap != nil }

    /// Whether the global shortcuts will work.
    ///
    /// macOS only creates an event tap for an app that has the
    /// Accessibility permission, so the presence of the tap is the
    /// dependable signal. `AXIsProcessTrusted()` is not usable for this: it
    /// is inherited from a trusted parent process.
    public var shortcutsWork: Bool {
        eventTap != nil && !tapWasDisabled
    }

    /// Registers a global hotkey. Re-registering the same id replaces it.
    public func register(id: String, hotKey: HotKey, handler: @escaping () -> Void) {
        registrations[id] = Registration(id: id, hotKey: hotKey, handler: handler)
        if eventTap == nil { start() }
    }

    public func unregister(id: String) {
        registrations.removeValue(forKey: id)
    }

    public func update(id: String, hotKey: HotKey) {
        registrations[id]?.hotKey = hotKey
    }

    /// Starts the event tap. Requires Accessibility permission.
    ///
    /// Creating a session event tap *fails* when the app has no Accessibility
    /// permission, which makes the success of this call the most dependable
    /// signal that the shortcuts will work. `AXIsProcessTrusted()` is not
    /// usable for the decision: it is inherited from a trusted parent
    /// process and so reports `true` for an app that macOS would not deliver
    /// any events to.
    @discardableResult
    public func start() -> Bool {
        guard eventTap == nil else { return true }
        // Do not keep retrying while the permission is missing, but allow a
        // retry once the user has granted it.
        if tapCreationFailed {
            guard AXIsProcessTrusted() else { return false }
            tapCreationFailed = false
        }

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
            | CGEventMask(1 << CGEventType.keyUp.rawValue)
            | CGEventMask(1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(refcon).takeUnretainedValue()
            return manager.handleEvent(type: type, event: event)
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: userInfo
        ) else {
            // The tap could not be created, which means the app is not
            // trusted and macOS would not deliver any key events to it.
            tapCreationFailed = true
            NSLog("[MacDitto] event tap could not be created: the Accessibility permission is missing")
            return false
        }

        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        NSLog("[MacDitto] event tap started")

        eventTap = tap
        self.runLoopSource = runLoopSource
        return true
    }

    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource!, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            self.localMonitor = nil
        }
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Re-enable the tap if the system disabled it (e.g. after a timeout).
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // A tap that the system disables straight away means the app is
            // not trusted: macOS creates the tap but does not deliver events
            // to it. Record that, so the app can tell the user.
            if type == .tapDisabledByUserInput {
                tapWasDisabled = true
                NSLog("[MacDitto] event tap was disabled by the system: the app is probably not trusted")
            }
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        // A key-up that belongs to a key we swallowed must be swallowed too.
        //
        // Otherwise the rest of the system sees a key-down without its
        // key-up and believes the key is still held down, which leaves the
        // key unusable until it is pressed again.
        if type == .keyUp {
            if swallowedKeys.remove(keyCode) != nil {
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        let flags = event.flags
        let activeFlags = NSEvent.ModifierFlags(
            rawValue: UInt(flags.rawValue & UInt64(NSEvent.ModifierFlags.deviceIndependentFlagsMask.rawValue))
        )

        for registration in registrations.values {
            let hotKey = registration.hotKey
            guard hotKey.keyCode == keyCode else { continue }
            // Compare only the modifiers we care about, ignoring caps lock etc.
            let relevant = NSEvent.ModifierFlags([.command, .control, .option, .shift])
            if (activeFlags.intersection(relevant)) == hotKey.modifiers {
                NSLog("[MacDitto] hotkey matched: %@", registration.id)
                DispatchQueue.main.async { registration.handler() }
                swallowedKeys.insert(keyCode)
                return nil   // swallow the event
            }
        }

        // Ditto-style two-key sequences (e.g. "d,v") use unmodified keys, so
        // they are matched after the modified hotkeys above.
        if doubleKeySequences.handle(keyCode: keyCode) {
            swallowedKeys.insert(keyCode)
            return nil   // swallow the event
        }

        // The clipboard popup gets the keys that no shortcut claimed. The tap
        // runs on the main run loop, so the interceptor is called on the main
        // thread.
        if let interceptor = keyInterceptor {
            let consumed = MainActor.assumeIsolated { interceptor(event) }
            if consumed {
                swallowedKeys.insert(keyCode)
                return nil   // swallow the event
            }
        }

        return Unmanaged.passUnretained(event)
    }

    /// Whether the app currently has Accessibility permission (required for
    /// the global event tap).
    ///
    /// **This is not reliable on its own.** `AXIsProcessTrusted()` is inherited
    /// from a trusted parent process, so an app launched from, say, a terminal
    /// that is itself trusted reports `true` even though macOS would not
    /// deliver events to its event tap. Use `isTapWorking` to find out
    /// whether the shortcuts will actually fire.
    public static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts the user to grant Accessibility permission.
    ///
    /// The prompt is what puts the app into the Accessibility list in System
    /// Settings, so it is worth calling even when
    /// `hasAccessibilityPermission` says `true`.
    public static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

}

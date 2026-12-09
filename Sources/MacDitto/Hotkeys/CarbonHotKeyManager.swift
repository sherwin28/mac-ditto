import Foundation
import AppKit
import Carbon.HIToolbox

/// Registers the app's global shortcuts with the Carbon hot key API.
///
/// ## Why this exists
///
/// The event tap behind `GlobalHotKeyManager` is invisible to macOS while a
/// secure text field has the focus. The system switches to *secure input
/// mode*, and from then on no key event reaches any event tap — not a
/// session tap, not an annotated session tap, not even a HID tap. A
/// password box is the everyday case: the shortcut that summons the
/// clipboard has to work there too, otherwise the key press simply falls
/// through to the application that has the focus.
///
/// Carbon hot keys are owned by the window server rather than by an event
/// tap, so they are still delivered while secure input mode is on. They are
/// registered next to the tap-based shortcuts, and `ShortcutTrigger` makes
/// sure that a shortcut which both mechanisms saw only runs once.
public final class CarbonHotKeyManager {

    public struct Registration {
        public let id: String
        public var hotKey: HotKey
        public let handler: () -> Void
    }

    private struct Entry {
        var registration: Registration
        /// The number that identifies the hot key to the window server.
        let number: Int
        var carbonRef: EventHotKeyRef?
    }

    private var entries: [String: Entry] = [:]

    /// Maps the window server's hot key number back to our registration id.
    private var numberToId: [Int: String] = [:]

    private var handlerRef: EventHandlerRef?
    private var nextNumber = 1

    /// Four-character code that marks the hot keys as ours.
    private static let signature: OSType = 0x4D44_5430   // 'MDT0'

    public init() {}

    /// Whether the Carbon hot keys are in place.
    ///
    /// The Carbon API needs no special permission, so this works even when
    /// the Accessibility permission is missing and the event tap cannot be
    /// created at all.
    public var isRunning: Bool { handlerRef != nil }

    /// Registers a shortcut. Re-registering the same id replaces it.
    public func register(id: String, hotKey: HotKey, handler: @escaping () -> Void) {
        unregister(id: id)
        installHandler()

        let number = nextNumber
        nextNumber += 1

        entries[id] = Entry(
            registration: Registration(id: id, hotKey: hotKey, handler: handler),
            number: number,
            carbonRef: nil
        )
        numberToId[number] = id
        registerCarbonHotKey(id: id)
    }

    public func unregister(id: String) {
        guard let entry = entries.removeValue(forKey: id) else { return }
        numberToId.removeValue(forKey: entry.number)
        if let ref = entry.carbonRef {
            UnregisterEventHotKey(ref)
        }
    }

    /// Points an existing registration at a different shortcut.
    public func update(id: String, hotKey: HotKey) {
        guard var entry = entries[id] else { return }
        entry.registration.hotKey = hotKey
        entries[id] = entry

        // The key code and the modifiers are baked into the Carbon
        // registration, so it has to be made again.
        if let ref = entry.carbonRef {
            UnregisterEventHotKey(ref)
            entry.carbonRef = nil
            entries[id] = entry
        }
        registerCarbonHotKey(id: id)
    }

    // MARK: - Carbon plumbing

    private func registerCarbonHotKey(id: String) {
        guard var entry = entries[id] else { return }

        let hotKeyID = EventHotKeyID(
            signature: CarbonHotKeyManager.signature,
            id: UInt32(entry.number)
        )

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(entry.registration.hotKey.keyCode),
            HotKey.carbonModifiers(for: entry.registration.hotKey.modifiers),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        if status == noErr, let ref {
            entry.carbonRef = ref
        } else {
            NSLog("[MacDitto] carbon hot key %@ could not be registered (status %d)", id, status)
        }
        entries[id] = entry
    }

    private func installHandler() {
        guard handlerRef == nil else { return }

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        var ref: EventHandlerRef?
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            carbonEventHandler,
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &ref
        )

        if status == noErr {
            handlerRef = ref
        } else {
            NSLog("[MacDitto] the carbon hot key handler could not be installed (status %d)", status)
        }
    }

    /// Handles a hot key press that the window server delivered.
    fileprivate func handleCarbonEvent(_ event: EventRef) -> OSStatus {
        // The direct object of a hot key event is the id that tells us
        // which of our shortcuts was pressed.
        var hotKeyID = EventHotKeyID()
        let status = withUnsafeMutablePointer(to: &hotKeyID) { pointer in
            GetEventParameter(
                event,
                EventParamName(UInt32(kEventParamDirectObject)),
                EventParamType(UInt32(typeEventHotKeyID)),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                UnsafeMutableRawPointer(pointer)
            )
        }
        guard status == noErr else { return status }

        guard let id = numberToId[Int(hotKeyID.id)],
              let entry = entries[id] else {
            return OSStatus(eventNotHandledErr)
        }

        NSLog("[MacDitto] carbon hotkey matched: %@", id)
        let handler = entry.registration.handler
        DispatchQueue.main.async { handler() }
        return noErr
    }
}

/// The Carbon event handler.
///
/// It has to be a plain C function pointer, so it cannot capture anything —
/// the manager is reached through the user data pointer instead.
private func carbonEventHandler(
    _ call: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    let manager = Unmanaged<CarbonHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    return manager.handleCarbonEvent(event)
}

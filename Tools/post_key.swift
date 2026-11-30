// Posts a key event to the session, so the frontmost app receives it.
//
// Usage: swift Tools/post_key.swift <keyCode> [shift]
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2, let keyCode = UInt16(args[1]) else {
    print("usage: post_key.swift <keyCode> [shift]")
    exit(1)
}
let shift = args.count > 2 && (args[2] == "shift" || args[2] == "1")

let source = CGEventSource(stateID: .hidSystemState)

if let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true) {
    if shift { down.flags = .maskShift }
    down.post(tap: .cgSessionEventTap)
}
usleep(60_000)
if let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) {
    if shift { up.flags = .maskShift }
    up.post(tap: .cgSessionEventTap)
}

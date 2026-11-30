import Foundation
import AppKit
import ApplicationServices

/// The options that go with a paste action.
///
/// Ditto's paste commands differ in two ways: the payload can be reduced to
/// plain text, and the clip can be left where it is instead of being moved
/// to the top of the history.
public struct PasteOptions {
    /// Paste only the plain-text form of the clip.
    public var plainTextOnly: Bool

    /// Keep the clip in its current position — Ditto's "Paste, Don't Change
    /// Clip Order".
    public var keepOrder: Bool

    public init(plainTextOnly: Bool = false, keepOrder: Bool = false) {
        self.plainTextOnly = plainTextOnly
        self.keepOrder = keepOrder
    }
}

/// Writes clip payloads to the pasteboard and pastes them into the previously
/// focused application.
///
/// Ditto's paste flow is: put the item on the clipboard, then send the
/// platform's paste keystroke (Ctrl+V by default) to the last window that had
/// focus. We do the same with Cmd+V on macOS.
public final class PasteEngine {

    /// Identifies the app that should receive the paste.
    public struct Target {
        public let bundleIdentifier: String
        public let pid: pid_t
        public let appName: String

        public init(bundleIdentifier: String, pid: pid_t, appName: String) {
            self.bundleIdentifier = bundleIdentifier
            self.pid = pid
            self.appName = appName
        }
    }

    private let pasteboard: NSPasteboard
    private var previousTarget: Target?

    /// The application the last paste was sent to.
    ///
    /// A paste activates that application, and the popup uses this to tell
    /// an ordinary switch to another app from its own paste.
    public private(set) var lastPasteTarget: Target?


    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    /// The app that owns the pasteboard right now — i.e. the app the user was
    /// working in when the popup was summoned.
    public var currentTarget: Target? {
        if let app = NSWorkspace.shared.frontmostApplication {
            return Target(
                bundleIdentifier: app.bundleIdentifier ?? "",
                pid: app.processIdentifier,
                appName: app.localizedName ?? ""
            )
        }
        return nil
    }

    /// Remembers the currently focused app so a paste can be delivered later,
    /// after the popup has taken focus.
    public func captureCurrentTarget() {
        previousTarget = currentTarget
    }

    /// Writes a payload to the pasteboard.
    ///
    /// - Parameters:
    ///   - payload: the payload to publish.
    ///   - clearFirst: whether the pasteboard is emptied first.
    ///   - fallbackText: text that is published when the payload itself does
    ///     not put any text on the pasteboard. Without it the target
    ///     application would have nothing to paste.
    public func write(
        _ payload: Clip.Payload,
        clearFirst: Bool = true,
        fallbackText: String? = nil
    ) {
        if clearFirst {
            pasteboard.clearContents()
        }

        // Whether the payload put text on the pasteboard.
        var wroteText = false

        switch payload {
        case .text(let string):
            pasteboard.setString(string, forType: .string)
            wroteText = true

        case .html(let html):
            pasteboard.setString(html, forType: .html)
            // HTML pastes usually need a plain-text fallback.
            let stripped = html.replacingOccurrences(
                of: "<[^>]+>", with: " ", options: .regularExpression
            )
            pasteboard.setString(stripped, forType: .string)
            wroteText = true

        case .richText(let data):
            // The RTF is only published when it really is RTF. An empty or
            // broken payload would leave the pasteboard without any text,
            // and the target application would paste nothing at all.
            if let text = RichTextBridge.plainText(fromRTF: data) {
                pasteboard.setData(data, forType: .rtf)
                pasteboard.setString(text, forType: .string)
                wroteText = true
            }

        case .image(let data):
            // The clip holds PNG data. Publishing it under the TIFF type
            // would hand PNG bytes to the applications that ask for TIFF,
            // and they would show a broken image — so the TIFF is converted.
            if let image = NSImage(data: data), let tiff = image.tiffRepresentation {
                pasteboard.setData(tiff, forType: .tiff)
            }
            pasteboard.setData(data, forType: .png)

        case .files(let urls):
            pasteboard.writeObjects(urls.map { $0 as NSURL })
        }

        // Safety net: the pasteboard must always hold something the target
        // application can paste.
        if !wroteText, let fallbackText, !fallbackText.isEmpty {
            pasteboard.setString(fallbackText, forType: .string)
        }
    }

    /// Writes the clip to the pasteboard and sends Cmd+V to the target app.
    ///
    /// - Parameters:
    ///   - clip: the clip to paste.
    ///   - target: the app to paste into; defaults to the remembered target.
    ///   - plainText: when true, only the plain-text form is pasted.
    public func paste(_ clip: Clip, into target: Target? = nil, plainText: Bool = false) {
        let payload: Clip.Payload

        if plainText {
            // "Plain Text Only" from Ditto's Special Paste menu.
            switch clip.primaryPayload {
            case .text(let s):
                payload = .text(s)
            case .html(let h):
                payload = .text(h.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression))
            case .richText(let d):
                payload = .text(RichTextBridge.plainText(fromRTF: d) ?? clip.text ?? clip.description)
            case .image, .files:
                payload = clip.primaryPayload
            }
        } else {
            payload = clip.primaryPayload
        }

        write(payload, fallbackText: clip.plainText)
        sendPaste(to: target ?? previousTarget ?? currentTarget)
    }

    /// Sends the paste keystroke to the given target application.
    public func sendPaste(to target: Target?) {
        guard let target else { return }
        lastPasteTarget = target

        // Bring the target app to the front, then send Cmd+V.
        activate(target)

        // Small delay so the app can process the activation before the
        // keystroke arrives.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.sendKeystroke(keyCode: 9, using: .maskCommand)  // kVK_ANSI_V = 9
        }
    }

    /// Sends the copy keystroke (Cmd+C) to the target app.
    public func sendCopy(to target: Target? = nil) {
        activate(target ?? previousTarget ?? currentTarget ?? nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.sendKeystroke(keyCode: 8, using: .maskCommand)  // kVK_ANSI_C = 8
        }
    }

    /// Sends the cut keystroke (Cmd+X) to the target app.
    public func sendCut(to target: Target? = nil) {
        activate(target ?? previousTarget ?? currentTarget ?? nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.sendKeystroke(keyCode: 7, using: .maskCommand)  // kVK_ANSI_X = 7
        }
    }

    /// Synthesises a key-down/key-up pair with the given modifiers.
    public func sendKeystroke(keyCode: CGKeyCode, using modifiers: CGEventFlags = []) {
        let source = CGEventSource(stateID: .hidSystemState)

        if let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true) {
            down.flags = modifiers
            down.post(tap: .cghidEventTap)
        }
        if let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) {
            up.flags = modifiers
            up.post(tap: .cghidEventTap)
        }
    }

    /// Activates the target application.
    private func activate(_ target: Target?) {
        guard let target, !target.bundleIdentifier.isEmpty else { return }
        if let app = NSRunningApplication(processIdentifier: target.pid) {
            app.activate(options: [])
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/"))
        }
    }
}

/// Helpers for converting rich text to plain text.
enum RichTextBridge {
    static func plainText(fromRTF data: Data) -> String? {
        guard let attributed = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        ) else { return nil }
        return attributed.string
    }
}

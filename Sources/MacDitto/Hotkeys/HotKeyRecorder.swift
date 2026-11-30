import SwiftUI
import AppKit

/// A view that records the next key combination the user presses.
///
/// `NSEvent` does not deliver key events to a plain SwiftUI view while it is
/// not focused, so the recorder is backed by an `NSView` that becomes the
/// first responder and captures `keyDown` directly.
final class KeyCaptureView: NSView {

    /// Called with the recorded combination, or `nil` if the key was ignored.
    var onCapture: ((HotKey?) -> Void)?

    /// Set while the user is recording.
    var isRecording = false {
        didSet { needsDisplay = true }
    }

    /// The combination that was recorded, for display.
    var recorded: HotKey? {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool { true }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        // The SwiftUI layer draws the content; nothing to do here.
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else { super.keyDown(with: event); return }

        // Ignore key presses with no modifiers — they would swallow ordinary
        // typing everywhere in the system.
        let modifiers = event.modifierFlags.intersection(
            [.command, .control, .option, .shift]
        )

        // The Escape key cancels recording.
        if event.keyCode == 53 && modifiers.isEmpty {
            isRecording = false
            onCapture?(nil)
            return
        }

        guard !modifiers.isEmpty else {
            NSSound.beep()
            return
        }

        // Use the character the user actually typed so the shortcut follows
        // the current keyboard layout, and fall back to the raw key code for
        // keys that produce no character (function keys, arrows, and so on).
        let characters = event.charactersIgnoringModifiers ?? ""
        let keyCode = HotKey.keyCode(forCharacters: characters, fallback: UInt16(event.keyCode))

        let hotKey = HotKey(keyCode: keyCode, modifiers: modifiers)
        recorded = hotKey
        isRecording = false
        onCapture?(hotKey)
    }

    override func flagsChanged(with event: NSEvent) {
        // Modifier-only presses do not complete a combination.
        super.flagsChanged(with: event)
    }
}

/// Describes a recorded shortcut in a human-readable way and lets the user
/// capture a new combination.
struct ShortcutField: View {

    @Binding var shortcut: String
    var title: String
    var onConflict: ((HotKey, String) -> Void)?

    @State private var isRecording = false
    @State private var conflictMessage: String?

    private var displayText: String {
        if isRecording {
            return L("hotkey.pressKeys")
        }
        if shortcut.isEmpty {
            return L("hotkey.noShortcut")
        }
        return HotKey(description: shortcut)?.displayString ?? shortcut
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(displayText)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(isRecording ? Color.accentColor : .primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(isRecording ? Color.accentColor : Color.clear, lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { startRecording() }

                Button(L("hotkey.record")) { startRecording() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))

                if !shortcut.isEmpty {
                    Button(L("hotkey.clear")) {
                        shortcut = ""
                        conflictMessage = nil
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
                }
            }

            if let conflictMessage {
                Label(conflictMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        }
        // The capture view needs a real size to be able to take focus, so it
        // is laid out behind the row rather than collapsed to zero.
        .background(
            HotKeyCaptureHost(isRecording: $isRecording, shortcut: $shortcut, onConflict: onConflict)
                .opacity(0)
                .frame(width: 1, height: 1)
        )
    }

    private func startRecording() {
        conflictMessage = nil
        isRecording = true
    }
}

/// Bridges the SwiftUI recorder and the AppKit capture view.
struct HotKeyCaptureHost: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var shortcut: String
    var onConflict: ((HotKey, String) -> Void)?

    func makeNSView(context: Context) -> KeyCaptureView {
        let view = KeyCaptureView()
        view.onCapture = { hotKey in
            DispatchQueue.main.async {
                isRecording = false
                guard let hotKey else { return }
                if let conflict = SystemShortcutConflict.describe(for: hotKey) {
                    onConflict?(hotKey, conflict)
                } else {
                    shortcut = hotKey.description
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: KeyCaptureView, context: Context) {
        guard isRecording != nsView.isRecording else { return }
        nsView.isRecording = isRecording

        if isRecording {
            // The capture view must be in the window and able to take focus
            // for key events to arrive.
            DispatchQueue.main.async {
                guard let window = nsView.window else { return }
                window.makeFirstResponder(nsView)
            }
        } else if nsView.window?.firstResponder === nsView {
            nsView.window?.makeFirstResponder(nil)
        }
    }
}

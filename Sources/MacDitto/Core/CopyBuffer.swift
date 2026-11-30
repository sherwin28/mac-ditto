import Foundation
import AppKit

/// Ditto's "Copy Buffers".
///
/// Ditto keeps up to three secondary buffers, each with its own paste, copy
/// and cut hot keys. Using a buffer works by:
/// 1. Saving the current clipboard content.
/// 2. Running the copy action (so the source application puts its selection
///    on the clipboard).
/// 3. Capturing the new clipboard content into the buffer.
/// 4. Restoring the original clipboard.
///
/// That way a buffer can hold the *current selection* of an application
/// without losing what was on the clipboard before.
public final class CopyBuffer: ObservableObject {

    /// The maximum number of buffers, matching Ditto's `MAX_COPY_BUFFER`.
    public static let maxBuffers = 3

    /// One buffer slot.
    public struct Buffer: Identifiable, Codable {
        public let id: Int
        /// The captured clipboard payload.
        public var payload: Clip.Payload?
        /// The text form, kept for easy display.
        public var text: String
        /// When the buffer was filled.
        public var capturedAt: Date?

        public init(id: Int, payload: Clip.Payload? = nil, text: String = "", capturedAt: Date? = nil) {
            self.id = id
            self.payload = payload
            self.text = text
            self.capturedAt = capturedAt
        }

        public var isEmpty: Bool { payload == nil }

        /// A short label for the menu.
        public var displayText: String {
            guard !isEmpty else { return L("copyBuffers.empty") }
            let flattened = text
                .split(separator: "\n", omittingEmptySubsequences: false)
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespaces)
            return String(flattened.prefix(60))
        }
    }

    @Published public private(set) var buffers: [Buffer]

    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        self.buffers = (1...CopyBuffer.maxBuffers).map { Buffer(id: $0) }
    }

    /// Fills a buffer with the current selection of the frontmost application.
    ///
    /// - Parameters:
    ///   - index: the buffer number (1...3).
    ///   - copyAction: performs the platform copy (Cmd+C) and waits for the
    ///     clipboard to change.
    public func fill(index: Int, using copyAction: @escaping () -> Void) {
        guard buffers.indices.contains(index - 1) else { return }

        // 1. Save the current clipboard.
        let saved = ClipboardSnapshot.capture(from: pasteboard)

        // 2. Ask the application to copy its selection.
        copyAction()

        // 3. Wait for the clipboard to change, then capture it.
        let deadline = Date().addingTimeInterval(1.5)
        let originalCount = pasteboard.changeCount

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }

            // Poll briefly for the clipboard to update.
            func captureIfChanged() {
                if self.pasteboard.changeCount != originalCount || Date() > deadline {
                    let payload = ClipboardSnapshot.payload(from: self.pasteboard)
                    let text = payload?.plainText ?? ""
                    self.buffers[index - 1] = Buffer(
                        id: index,
                        payload: payload,
                        text: text,
                        capturedAt: Date()
                    )
                    // 4. Restore the original clipboard.
                    saved.restore(to: self.pasteboard)
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        captureIfChanged()
                    }
                }
            }
            captureIfChanged()
        }
    }

    /// Writes a buffer's content to the pasteboard.
    public func paste(index: Int) {
        guard buffers.indices.contains(index - 1),
              let payload = buffers[index - 1].payload else { return }
        ClipboardSnapshot.write(payload, to: pasteboard)
    }
}

/// Captures and restores pasteboard contents.
enum ClipboardSnapshot {

    /// A snapshot of the pasteboard's contents.
    struct Snapshot {
        var strings: [(String, String)] = []   // (type, value)
        var data: [(String, Data)] = []
        var urls: [URL] = []
        var imageData: Data?

        /// Writes the snapshot back to the pasteboard.
        func restore(to pasteboard: NSPasteboard) {
            pasteboard.clearContents()
            if !urls.isEmpty {
                pasteboard.writeObjects(urls.map { $0 as NSURL })
            }
            for (type, value) in strings {
                pasteboard.setString(value, forType: NSPasteboard.PasteboardType(type))
            }
            for (type, value) in data {
                pasteboard.setData(value, forType: NSPasteboard.PasteboardType(type))
            }
            if let imageData {
                pasteboard.setData(imageData, forType: .tiff)
            }
        }
    }

    static func capture(from pasteboard: NSPasteboard) -> Snapshot {
        var snapshot = Snapshot()

        if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] {
            snapshot.urls = urls
        }
        if let image = NSImage(pasteboard: pasteboard),
           let tiff = image.tiffRepresentation {
            snapshot.imageData = tiff
        }
        for type in pasteboard.types ?? [] {
            if let string = pasteboard.string(forType: type) {
                snapshot.strings.append((type.rawValue, string))
            } else if let d = pasteboard.data(forType: type) {
                snapshot.data.append((type.rawValue, d))
            }
        }
        return snapshot
    }

    /// Reads the pasteboard into a clip payload.
    static func payload(from pasteboard: NSPasteboard) -> Clip.Payload? {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
           !urls.isEmpty {
            return .files(urls)
        }
        if let image = NSImage(pasteboard: pasteboard),
           let tiff = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiff),
           let png = bitmap.representation(using: .png, properties: [:]) {
            return .image(png)
        }
        var richText: Data?
        var html: String?
        if let rtf = pasteboard.data(forType: .rtf) { richText = rtf }
        if let h = pasteboard.string(forType: .html) { html = h }
        if let string = pasteboard.string(forType: .string),
           !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .text(string)
        }
        _ = (richText, html)
        return nil
    }

    /// Writes a clip payload to the pasteboard.
    static func write(_ payload: Clip.Payload, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        switch payload {
        case .text(let s):
            pasteboard.setString(s, forType: .string)
        case .html(let h):
            pasteboard.setString(h, forType: .html)
        case .richText(let d):
            pasteboard.setData(d, forType: .rtf)
        case .image(let d):
            pasteboard.setData(d, forType: .png)
        case .files(let urls):
            pasteboard.writeObjects(urls.map { $0 as NSURL })
        }
    }
}

import Foundation
import AppKit
import UniformTypeIdentifiers

/// Watches the system pasteboard and reports new clipboard content.
///
/// Ditto hooks the Windows clipboard and stores every distinct item it sees.
/// macOS has no public clipboard-change notification, so we poll the pasteboard
/// on a short timer and compare a change counter, which is the standard approach
/// used by macOS clipboard managers.
public final class ClipboardMonitor {

    public struct Payload {
        public let kind: Clip.ContentKind
        public let text: String?
        public let richText: Data?
        public let html: String?
        public let imageData: Data?
        public let fileURLs: [URL]?
        public let sourceApp: String?

        public init(
            kind: Clip.ContentKind,
            text: String? = nil,
            richText: Data? = nil,
            html: String? = nil,
            imageData: Data? = nil,
            fileURLs: [URL]? = nil,
            sourceApp: String? = nil
        ) {
            self.kind = kind
            self.text = text
            self.richText = richText
            self.html = html
            self.imageData = imageData
            self.fileURLs = fileURLs
            self.sourceApp = sourceApp
        }
    }

    /// Called on the main queue whenever new clipboard content is detected.
    public var onCopy: ((Payload) -> Void)?

    private let pasteboard: NSPasteboard
    private var timer: Timer?
    private var lastChangeCount: Int = -1
    private var isReading = false

    /// Number of consecutive polls with no change.
    private var idleTicks = 0

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
    }

    public func start(interval: TimeInterval = 0.35) {
        guard timer == nil else { return }
        lastChangeCount = pasteboard.changeCount
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.poll()
        }
        // Common mode so the timer keeps firing while a menu is open.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Force the next poll to treat the pasteboard as changed (used after we
    /// write to the pasteboard ourselves, so we don't re-capture our own paste).
    public func ignoreCurrentChange() {
        lastChangeCount = pasteboard.changeCount
        idleTicks = 0
    }

    private func poll() {
        guard !isReading else { return }
        let count = pasteboard.changeCount
        guard count != lastChangeCount else {
            idleTicks += 1
            return
        }
        lastChangeCount = count
        idleTicks = 0

        isReading = true
        defer { isReading = false }

        if let payload = readPayload() {
            onCopy?(payload)
        }
    }

    /// Reads the current pasteboard content into a payload, preferring the
    /// richest representation available (matching Ditto's multi-format capture).
    private func readPayload() -> Payload? {
        // Files take priority: a file drag copies a file URL list.
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
           !urls.isEmpty {
            let fileURLs = urls.filter { $0.isFileURL }
            if !fileURLs.isEmpty {
                return Payload(kind: .files, fileURLs: fileURLs, sourceApp: frontmostAppName())
            }
        }

        // Images.
        if let image = NSImage(pasteboard: pasteboard) {
            if let tiff = image.tiffRepresentation,
               let bitmap = NSBitmapImageRep(data: tiff),
               let png = bitmap.representation(using: .png, properties: [:]) {
                return Payload(kind: .image, imageData: png, sourceApp: frontmostAppName())
            }
        }

        // Rich text / HTML, tracked alongside plain text like Ditto's
        // CF_RTF and CF_HTML aggregators.
        var richText: Data?
        var html: String?
        if let rtfd = pasteboard.data(forType: .rtf) { richText = rtfd }
        if let h = pasteboard.string(forType: .html) { html = h }

        if let string = pasteboard.string(forType: .string) {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let kind: Clip.ContentKind = (richText != nil || html != nil) ? .richText : .text
            return Payload(
                kind: kind,
                text: string,
                richText: richText,
                html: html,
                sourceApp: frontmostAppName()
            )
        }

        return nil
    }

    /// Best-effort name of the app that currently owns the pasteboard.
    private func frontmostAppName() -> String? {
        NSWorkspace.shared.frontmostApplication?.localizedName
    }
}

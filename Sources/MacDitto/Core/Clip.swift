import Foundation
import AppKit

/// A single clipboard entry, mirroring Ditto's `CClip` record.
///
/// Ditto stores every clipboard item in a database with a description, a creation
/// date and an optional set of "quick properties" (hot key, sticky ordering,
/// never-auto-delete). This type models the same concepts in a Swift-native way.
public final class Clip: Identifiable, Hashable, Codable {
    public let id: UUID

    /// Stable ordering key. Ditto keeps clips in a list and lets the user move
    /// items up/down; we use a monotonically increasing counter so ordering is
    /// stable across launches and cheap to persist.
    public var sortIndex: Int64

    /// The clip's display text (Ditto's "Description" column).
    public var description: String

    /// Full clipboard payload for text-like clips (Ditto stores RTF/HTML variants
    /// separately; we keep the rich variants in `richText`/`html`).
    public var text: String?

    /// Rich text (RTF) payload, stored as archived data.
    public var richText: Data?

    /// HTML payload, stored as UTF-8 data.
    public var html: String?

    /// Image payload stored as PNG data.
    public var imageData: Data?

    /// File URLs (CF_HDROP equivalent) payload.
    public var fileURLs: [URL]?

    /// Which kind of content this clip primarily holds. Ditto supports a wide
    /// range of clipboard formats; on macOS the common ones are these four.
    public enum ContentKind: String, Codable, Sendable, CaseIterable {
        case text
        case richText
        case html
        case image
        case files

        /// A translated name for the content kind, shown in the detail view.
        public var localizedName: String {
            switch self {
            case .text: return L("kind.text")
            case .richText: return L("kind.richText")
            case .html: return L("kind.html")
            case .image: return L("kind.image")
            case .files: return L("kind.files")
            }
        }
    }

    public var kind: ContentKind

    public var createdAt: Date

    /// Ditto's "sticky" clips: pinned to the top (or bottom) of the list and
    /// excluded from automatic deletion.
    public var isSticky: Bool = false

    /// Which sticky slot this clip occupies. Ditto allows one "Top Sticky"
    /// and one "Last Sticky" clip per group.
    public enum StickySlot: String, Codable, Sendable {
        case top
        case last
    }

    public var stickyPosition: StickySlot?

    /// Ditto's "Never Auto Delete" quick property. Clips with this set are
    /// never removed by the expiry/trim logic.
    public var neverAutoDelete: Bool = false

    /// Optional quick hotkey assigned to this clip (Ditto's "Remove Hot Key").
    public var hotKey: Int?

    /// Marks the clip as user-marked for easy access.
    ///
    /// Note: upstream Ditto has no "favourites" concept — its equivalents are
    /// the sticky clips and the "Never Auto Delete" property. We keep this
    /// flag as a convenience over those, and surface it in the UI alongside
    /// the Ditto-native properties.
    public var isFavorite: Bool = false

    /// Number of times this clip has been pasted.
    public var pasteCount: Int = 0

    /// App that produced this clip, when known (Ditto tracks a "copy reason").
    public var sourceApp: String?

    /// The group this clip belongs to, or `nil` for the top level.
    ///
    /// Ditto stores this as `lParentID` on the clip row; groups and clips
    /// live in the same table and are distinguished by `bIsGroup`.
    public var groupID: UUID?

    public init(
        id: UUID = UUID(),
        sortIndex: Int64,
        description: String,
        text: String? = nil,
        richText: Data? = nil,
        html: String? = nil,
        imageData: Data? = nil,
        fileURLs: [URL]? = nil,
        kind: ContentKind,
        createdAt: Date = Date(),
        isSticky: Bool = false,
        neverAutoDelete: Bool = false,
        hotKey: Int? = nil,
        isFavorite: Bool = false,
        pasteCount: Int = 0,
        groupID: UUID? = nil,
        sourceApp: String? = nil
    ) {
        self.id = id
        self.sortIndex = sortIndex
        self.description = description
        self.text = text
        self.richText = richText
        self.html = html
        self.imageData = imageData
        self.fileURLs = fileURLs
        self.kind = kind
        self.createdAt = createdAt
        self.isSticky = isSticky
        self.neverAutoDelete = neverAutoDelete
        self.hotKey = hotKey
        self.isFavorite = isFavorite
        self.pasteCount = pasteCount
        self.groupID = groupID
        self.sourceApp = sourceApp
    }

    /// The payload actually written to the pasteboard when this clip is pasted.
    ///
    /// A rich-text clip does not always carry RTF data: a copy from a web
    /// page or from an Electron app brings HTML and plain text but no RTF.
    /// Pasting the missing RTF would put an *empty* payload on the
    /// pasteboard, and the target application would paste nothing at all —
    /// so the plain text is used whenever the RTF is missing or unusable.
    public var primaryPayload: Payload {
        switch kind {
        case .text:
            return .text(text ?? description)
        case .richText:
            if let richText, !richText.isEmpty,
               RichTextBridge.plainText(fromRTF: richText) != nil {
                return .richText(richText)
            }
            if let text, !text.isEmpty { return .text(text) }
            if let html, !html.isEmpty { return .html(html) }
            return .text(description)
        case .html:
            if let html, !html.isEmpty { return .html(html) }
            return .text(text ?? description)
        case .image:
            return .image(imageData ?? Data())
        case .files:
            return .files(fileURLs ?? [])
        }
    }

    /// The plain-text form of the clip.
    ///
    /// This is what the pasteboard falls back to when the richest form of the
    /// clip is not available — it is always safe to paste.
    public var plainText: String {
        switch kind {
        case .text:
            return text ?? description
        case .richText:
            if let richText, let plain = RichTextBridge.plainText(fromRTF: richText) {
                return plain
            }
            return text ?? description
        case .html:
            if let html, !html.isEmpty {
                return html.replacingOccurrences(
                    of: "<[^>]+>", with: " ", options: .regularExpression
                )
            }
            return text ?? description
        case .image:
            return description
        case .files:
            return fileURLs?.map(\.path).joined(separator: "\n") ?? description
        }
    }

    /// A clipboard payload, corresponding to the pasteboard types we support.
    public enum Payload: Codable {
        case text(String)
        case richText(Data)
        case html(String)
        case image(Data)
        case files([URL])

        public var plainText: String? {
            switch self {
            case .text(let s): return s
            case .html(let s): return s
            // RTF is not UTF-8 — the text has to be extracted from it.
            case .richText(let d): return RichTextBridge.plainText(fromRTF: d)
            case .image, .files: return nil
            }
        }
    }

    /// The description as shown in the list.
    ///
    /// Ditto stores the description with embedded newlines intact (truncated
    /// to 500 characters), and renders it wrapped in the list view.
    public var displayDescription: String {
        description
    }

    /// Whether this clip can be searched/compared as plain text.
    public var searchableText: String {
        switch kind {
        case .text: return text ?? description
        case .html: return html ?? description
        case .richText:
            if let d = richText, let s = String(data: d, encoding: .utf8) { return s }
            return description
        case .image: return description
        case .files:
            return (fileURLs ?? []).map(\.path).joined(separator: "\n")
        }
    }

    public static func == (lhs: Clip, rhs: Clip) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

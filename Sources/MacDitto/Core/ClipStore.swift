import Foundation
import AppKit
import Combine

/// In-memory store of clipboard history with disk persistence.
///
/// Ditto keeps its history in a SQLite database. We keep the same semantics —
/// clips are ordered, the list is trimmed to `maxEntries`, "sticky" clips are
/// never trimmed, and expired entries are removed — but persist as JSON in
/// Application Support so there is no native dependency to build.
public final class ClipStore: ObservableObject {

    @Published public private(set) var clips: [Clip] = []
    @Published public private(set) var groups: [Group] = []
    @Published public private(set) var lastError: String?

    /// The group currently being viewed. `nil` means the top level.
    @Published public var currentGroupID: UUID? = nil

    /// Ditto's internal clip clipboard, used by Ctrl-X / Ctrl-C / Ctrl-V to
    /// move clips between groups. This bypasses the system clipboard.
    @Published public private(set) var groupClipboard: [Clip] = []

    /// The store location, mirroring Ditto's `GetDBPath`.
    ///
    /// Ditto keeps its database in the user's application data folder and
    /// allows the path to be overridden. We support the same override through
    /// the `MACDITTO_DATA_DIR` environment variable, which is also handy for
    /// portable installs and testing.
    public static var databaseURL: URL {
        let base: URL
        if let override = ProcessInfo.processInfo.environment["MACDITTO_DATA_DIR"],
           !override.isEmpty {
            base = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            base = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
        }
        let dir = base.appendingPathComponent("MacDitto", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("ditto-history.json")
    }

    private var nextSortIndex: Int64 = 0
    private var nextGroupSortIndex: Int64 = 0
    private let options: Options
    private var saveWorkItem: DispatchWorkItem?

    public init(options: Options = .shared) {
        self.options = options
        load()
    }

    // MARK: - Mutation

    /// Adds a new clip from clipboard payload, honouring the duplicate rules.
    /// - Returns: the newly created clip, or `nil` when the payload was rejected.
    @discardableResult
    public func add(
        kind: Clip.ContentKind,
        text: String? = nil,
        richText: Data? = nil,
        html: String? = nil,
        imageData: Data? = nil,
        fileURLs: [URL]? = nil,
        sourceApp: String? = nil
    ) -> Clip? {
        let description = ClipStore.makeDescription(
            kind: kind, text: text, html: html, imageData: imageData, fileURLs: fileURLs
        )

        guard !description.isEmpty else { return nil }

        // Ditto's duplicate handling: by default duplicates are not allowed,
        // but a back-to-back duplicate is also suppressed separately.
        if !options.allowDuplicates {
            if let existing = clips.first(where: { $0.description == description }) {
                if !options.allowBackToBackDuplicates {
                    // Move the existing clip to the top, like Ditto does when
                    // "Move Clips on Copy" is enabled.
                    touch(existing)
                    scheduleSave()
                }
                return nil
            }
        }

        let clip = Clip(
            sortIndex: nextSortIndex,
            description: description,
            text: text,
            richText: richText,
            html: html,
            imageData: imageData,
            fileURLs: fileURLs,
            kind: kind,
            createdAt: Date(),
            groupID: currentGroupID,
            sourceApp: sourceApp
        )
        nextSortIndex += 1

        // Sticky clips live at the top of the list and are never trimmed.
        clips.insert(clip, at: 0)
        trimExcess()
        scheduleSave()
        return clip
    }

    /// Builds the description Ditto shows in the list.
    ///
    /// Ditto's `CClip::SetDescFromText` stores the *entire* clipboard text and
    /// then truncates it to `DescTextSize` characters (default 500), keeping
    /// embedded newlines intact. Files use "Copied File - " / "Copied Files - "
    /// followed by up to five entries of "<foldername> - <full path>".
    static func makeDescription(
        kind: Clip.ContentKind,
        text: String?,
        html: String?,
        imageData: Data?,
        fileURLs: [URL]?
    ) -> String {
        switch kind {
        case .text, .richText:
            let source = text ?? ""
            return String(source.prefix(descriptionTextSize))
        case .html:
            // Ditto falls back to the format name for HTML-only clips; we
            // show a readable plain-text rendering of the markup.
            let stripped = (html ?? "").replacingOccurrences(
                of: "<[^>]+>", with: " ", options: .regularExpression
            )
            return String(stripped.prefix(descriptionTextSize))
        case .image:
            if let imageData, let image = NSImage(data: imageData) {
                let size = image.size
                return L("clip.imageSize", Int(size.width), Int(size.height))
            }
            return L("kind.image")
        case .files:
            guard let fileURLs, !fileURLs.isEmpty else { return L("kind.files") }
            let header = fileURLs.count == 1 ? L("clip.copiedFile") : L("clip.copiedFiles")
            // Ditto lists up to five files as "<foldername> - <full path>".
            let listing = fileURLs.prefix(5).map { url in
                let folder = url.deletingLastPathComponent().lastPathComponent
                return "\(folder) - \(url.path)"
            }.joined(separator: "\n")
            return header + listing
        }
    }

    /// Ditto's `DescTextSize` default.
    static let descriptionTextSize = 500

    public func delete(_ clip: Clip) {
        clips.removeAll { $0.id == clip.id }
        scheduleSave()
    }

    public func delete(at offsets: IndexSet, in list: [Clip]) {
        let ids = offsets.map { list[$0].id }
        clips.removeAll { ids.contains($0.id) }
        scheduleSave()
    }

    public func deleteAll() {
        clips.removeAll()
        scheduleSave()
    }

    /// Ditto's "Delete All Non Used Clips": removes everything that was never
    /// pasted.
    public func deleteAllNonUsed() {
        clips.removeAll { $0.pasteCount == 0 && !$0.isSticky && !$0.isFavorite }
        scheduleSave()
    }

    /// Moves a clip up/down/top/last in the list (Ditto's "Clip Order" menu).
    public enum Order {
        case top, up, down, last
    }

    public func move(_ clip: Clip, to order: Order) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        clips.remove(at: index)
        switch order {
        case .top:
            clips.insert(clip, at: 0)
        case .up:
            clips.insert(clip, at: max(0, index - 1))
        case .down:
            clips.insert(clip, at: min(clips.count, index + 1))
        case .last:
            clips.append(clip)
        }
        scheduleSave()
    }

    public func toggleFavorite(_ clip: Clip) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        clips[index].isFavorite.toggle()
        scheduleSave()
    }

    public func setSticky(_ clip: Clip, sticky: Bool, position: StickyPosition = .top) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        clips[index].isSticky = sticky
        clips[index].stickyPosition = sticky
            ? (position == .top ? Clip.StickySlot.top : Clip.StickySlot.last)
            : nil
        // The clip is taken out before it is put back, so the element that
        // has to be re-inserted has to be held on to — `clips[index]` would
        // point at a different clip once the removal shifted the list.
        let moved = clips.remove(at: index)
        if sticky, position == .top {
            clips.insert(moved, at: 0)
        } else if sticky {
            clips.append(moved)
        } else {
            clips.insert(moved, at: index)
        }
        scheduleSave()
    }

    public enum StickyPosition { case top, last }

    /// Ditto allows at most one "Top Sticky" clip and one "Last Sticky" clip
    /// per group. This replaces the existing top sticky clip with `clip`.
    public func replaceTopSticky(_ clip: Clip) {
        // Clear the previous top sticky clip.
        for index in clips.indices where clips[index].isSticky && clips[index].stickyPosition == .top {
            clips[index].isSticky = false
        }
        setSticky(clip, sticky: true, position: .top)
    }

    /// Records that a clip was pasted.
    ///
    /// - Parameters:
    ///   - clip: the clip that was used.
    ///   - moveToTop: whether the clip moves to the front of the history.
    ///     Ditto puts the entry the user just used at the top of the list,
    ///     so the history reads "most recently used first".
    public func markPasted(_ clip: Clip, moveToTop: Bool) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        clips[index].pasteCount += 1
        if options.updateTimeOnPaste {
            clips[index].createdAt = Date()
        }
        if moveToTop {
            reorderToFront(clip)
        }
        scheduleSave()
    }

    /// Moves a clip to the front of the history.
    ///
    /// This is the "most recently used first" ordering: the entry the user
    /// just picked sits at the top of the list until something else is used.
    ///
    /// A "top sticky" clip is pinned there by the user, so it keeps its
    /// place and the moved clip lands directly below it.
    public func moveToFront(_ clip: Clip) {
        reorderToFront(clip)
        scheduleSave()
    }

    /// Moves a clip to the front of the list, without saving.
    private func reorderToFront(_ clip: Clip) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        // The clip is taken out before it is put back, so the element that
        // has to be re-inserted has to be held on to — `clips[index]` would
        // point at a different clip once the removal shifted the list.
        let moved = clips.remove(at: index)
        let pinned = clips.prefix(while: { $0.isSticky && $0.stickyPosition == .top }).count
        clips.insert(moved, at: pinned)
    }

    /// Re-inserts a clip at the top of the list (Ditto's "Move Clips on Copy").
    private func touch(_ clip: Clip) {
        reorderToFront(clip)
    }

    // MARK: - Trimming

    /// Enforces `maxEntries`, keeping sticky and favourite clips.
    private func trimExcess() {
        guard options.checkForMaxEntries else { return }
        let limit = max(1, options.maxEntries)
        var protectedCount = clips.filter { $0.isSticky || $0.isFavorite }.count
        var result: [Clip] = []
        for clip in clips {
            if result.count < limit || clip.isSticky || clip.isFavorite {
                result.append(clip)
            } else {
                protectedCount += 0
            }
        }
        clips = result
    }

    /// Removes the oldest expired entries (Ditto's "ExpiredEntries").
    public func expireOldEntries() {
        let limit = max(0, options.expiredEntries)
        guard limit > 0 else { return }
        var removable = clips.filter { !$0.isSticky && !$0.neverAutoDelete && !$0.isFavorite }
        guard removable.count > limit else { return }
        let excess = removable.count - limit
        removable.sort { $0.createdAt < $1.createdAt }
        let doomed = Set(removable.prefix(excess).map(\.id))
        clips.removeAll { doomed.contains($0.id) }
        scheduleSave()
    }

    // MARK: - Groups

    /// Creates a new group.
    @discardableResult
    public func createGroup(name: String, parentID: UUID? = nil) -> Group {
        let group = Group(
            name: name,
            parentID: parentID,
            sortIndex: nextGroupSortIndex
        )
        nextGroupSortIndex += 1
        groups.append(group)
        scheduleSave()
        return group
    }

    public func renameGroup(_ group: Group, to name: String) {
        guard let index = groups.firstIndex(where: { $0.id == group.id }) else { return }
        groups[index].name = name
        scheduleSave()
    }

    /// Deletes a group. Ditto moves the group's clips and subgroups up to the
    /// parent rather than deleting them.
    public func deleteGroup(_ group: Group) {
        // Move clips and child groups to the parent.
        for index in clips.indices where clips[index].groupID == group.id {
            clips[index].groupID = group.parentID
        }
        for index in groups.indices where groups[index].parentID == group.id {
            groups[index].parentID = group.parentID
        }
        groups.removeAll { $0.id == group.id }

        if currentGroupID == group.id {
            currentGroupID = group.parentID
        }
        scheduleSave()
    }

    /// Moves a clip into a group (`nil` = top level).
    public func move(_ clip: Clip, toGroup groupID: UUID?) {
        guard let index = clips.firstIndex(where: { $0.id == clip.id }) else { return }
        clips[index].groupID = groupID
        scheduleSave()
    }

    /// Moves several clips into a group.
    public func move(_ clipsToMove: [Clip], toGroup groupID: UUID?) {
        let ids = Set(clipsToMove.map(\.id))
        for index in clips.indices where ids.contains(clips[index].id) {
            clips[index].groupID = groupID
        }
        scheduleSave()
    }

    /// The clips inside a group (`nil` = top level).
    public func clips(inGroup groupID: UUID?) -> [Clip] {
        clips.filter { $0.groupID == groupID }
    }

    /// The groups directly inside a group (`nil` = top level).
    public func groups(inParent parentID: UUID?) -> [Group] {
        groups.filter { $0.parentID == parentID }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    /// Builds the group tree for display.
    public func groupTree() -> [GroupNode] {
        func build(parentID: UUID?) -> [GroupNode] {
            groups(inParent: parentID).map { group in
                GroupNode(
                    group: group,
                    children: build(parentID: group.id),
                    clipCount: clips.filter { $0.groupID == group.id }.count
                )
            }
        }
        return build(parentID: nil)
    }

    /// The path from the top level down to a group.
    public func groupPath(to groupID: UUID?) -> [Group] {
        guard let groupID else { return [] }
        var path: [Group] = []
        var current = groups.first { $0.id == groupID }
        while let group = current {
            path.insert(group, at: 0)
            guard let parentID = group.parentID else { break }
            current = groups.first { $0.id == parentID }
        }
        return path
    }

    /// Enters a group (Ditto's "Enter Group" — Enter on a group row opens it).
    public func enterGroup(_ group: Group) {
        currentGroupID = group.id
    }

    /// Goes back to the parent group (Ditto's Backspace = "Go to the Parent Group").
    public func goToParentGroup() {
        guard let current = currentGroupID,
              let group = groups.first(where: { $0.id == current }) else {
            currentGroupID = nil
            return
        }
        currentGroupID = group.parentID
    }

    // MARK: - Internal clip clipboard (Ditto's group cut/copy/paste)

    /// Ditto's Ctrl-X / Ctrl-C / Ctrl-V operate on clips and groups using an
    /// internal clipboard that bypasses the system clipboard.
    public func copyToGroupClipboard(_ clipsToCopy: [Clip]) {
        groupClipboard = clipsToCopy
    }

    public func cutToGroupClipboard(_ clipsToCut: [Clip]) {
        groupClipboard = clipsToCut
        for clip in clipsToCut {
            delete(clip)
        }
    }

    /// Pastes the internal clipboard into the current group.
    public func pasteFromGroupClipboard() {
        guard !groupClipboard.isEmpty else { return }
        var nextIndex = nextSortIndex
        for clip in groupClipboard {
            let copy = Clip(
                sortIndex: nextIndex,
                description: clip.description,
                text: clip.text,
                richText: clip.richText,
                html: clip.html,
                imageData: clip.imageData,
                fileURLs: clip.fileURLs,
                kind: clip.kind,
                createdAt: Date(),
                groupID: currentGroupID,
                sourceApp: clip.sourceApp
            )
            nextIndex += 1
            clips.insert(copy, at: 0)
        }
        nextSortIndex = nextIndex
        scheduleSave()
    }

    // MARK: - Persistence

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.save() }
        saveWorkItem = item
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.4, execute: item)
    }

    public func save() {
        let snapshot = StoredState(clips: clips, groups: groups)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        do {
            try data.write(to: ClipStore.databaseURL, options: .atomic)
            DispatchQueue.main.async { self.lastError = nil }
        } catch {
            DispatchQueue.main.async { self.lastError = error.localizedDescription }
        }
    }

    private func load() {
        let url = ClipStore.databaseURL
        guard let data = try? Data(contentsOf: url) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // The store was originally a bare array of clips; support that format
        // so existing histories keep working.
        if let loaded = try? decoder.decode([Clip].self, from: data) {
            clips = loaded
            nextSortIndex = (loaded.map(\.sortIndex).max() ?? 0) + 1
            return
        }

        guard let state = try? decoder.decode(StoredState.self, from: data) else { return }
        clips = state.clips
        groups = state.groups
        nextSortIndex = (state.clips.map(\.sortIndex).max() ?? 0) + 1
        nextGroupSortIndex = (state.groups.map(\.sortIndex).max() ?? 0) + 1
    }

    /// The persisted shape of the store.
    private struct StoredState: Codable {
        var clips: [Clip]
        var groups: [Group]
    }
}

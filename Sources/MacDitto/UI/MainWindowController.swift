import SwiftUI
import AppKit

/// The main application window — Ditto's full clipboard history browser.
///
/// Ditto shows a hierarchy of groups in a tree view and lets you browse the
/// clips inside each group; we mirror that in the sidebar.
struct MainWindowView: View {
    @ObservedObject var store: ClipStore
    @ObservedObject var options: Options

    @State private var searchText = ""
    @State private var selection: UUID?
    @State private var showingPreferences = false
    @State private var showingFavoritesOnly = false
    @State private var renamingGroup: Group?
    @State private var newGroupName: String = ""

    var onPaste: (Clip, PasteOptions) -> Void = { _, _ in }

    /// The clips shown in the detail pane — the current group's clips, or all
    /// clips when no group is selected.
    private var filteredClips: [Clip] {
        var result = store.clips(inGroup: store.currentGroupID)

        if showingFavoritesOnly {
            result = result.filter(\.isFavorite)
        }

        guard !searchText.isEmpty else { return result }
        return result.filter {
            $0.description.localizedCaseInsensitiveContains(searchText)
                || $0.searchableText.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            VStack(spacing: 0) {
                toolbar
                Divider()
                clipList
            }
        }
        .frame(minWidth: 760, minHeight: 480)
        .sheet(isPresented: $showingPreferences) {
            PreferencesView(
                options: options,
                store: store,
                exclusionRules: ExclusionRules(),
                copyBuffers: CopyBuffer()
            )
        }
        .alert(L("main.renameGroup"), isPresented: renameBinding) {
            TextField(L("main.name"), text: $newGroupName)
            Button(L("main.cancel"), role: .cancel) { }
            Button(L("main.rename")) {
                if let group = renamingGroup, !newGroupName.isEmpty {
                    store.renameGroup(group, to: newGroupName)
                }
            }
        }
    }

    private var renameBinding: Binding<Bool> {
        Binding(
            get: { renamingGroup != nil },
            set: { if !$0 { renamingGroup = nil } }
        )
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List {
            Section(L("main.history")) {
                Label(L("main.allClips"), systemImage: "tray.full")
                    .badge(store.clips.count)
                    .contentShape(Rectangle())
                    .onTapGesture { store.currentGroupID = nil }

                Label(L("main.starred"), systemImage: "star.fill")
                    .badge(store.clips.filter(\.isFavorite).count)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        showingFavoritesOnly = true
                        store.currentGroupID = nil
                    }

                Label(L("main.sticky"), systemImage: "pin.fill")
                    .badge(store.clips.filter(\.isSticky).count)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        showingFavoritesOnly = false
                        store.currentGroupID = nil
                    }
            }

            Section(L("main.groups")) {
                if store.groupTree().isEmpty {
                    Text(L("main.noGroupsYet"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.groupTree()) { node in
                        GroupTreeRow(
                            node: node,
                            store: store,
                            onRename: { group in
                                renamingGroup = group
                                newGroupName = group.name
                            }
                        )
                    }
                }

                Button {
                    store.createGroup(name: uniqueGroupName())
                } label: {
                    Label(L("main.newGroup"), systemImage: "plus")
                }
            }

            Section(L("main.actions")) {
                Button {
                    store.deleteAllNonUsed()
                } label: {
                    Label(L("main.deleteUnusedClips"), systemImage: "trash")
                }
                Button {
                    store.deleteAll()
                } label: {
                    Label(L("main.deleteAll"), systemImage: "trash")
                }
            }
        }
    }

    /// Ditto prompts for a new group name; we generate a unique default so
    /// groups stay distinguishable.
    private func uniqueGroupName() -> String {
        let base = L("main.newGroup")
        let existing = Set(store.groups.map(\.name))
        if !existing.contains(base) { return base }
        var index = 2
        while existing.contains("\(base) \(index)") { index += 1 }
        return "\(base) \(index)"
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack {
            if let group = store.groups.first(where: { $0.id == store.currentGroupID }) {
                // Breadcrumb showing the group path, like Ditto's group tree.
                HStack(spacing: 4) {
                    Button {
                        store.currentGroupID = nil
                    } label: {
                        Label(L("main.allClips"), systemImage: "tray.full")
                    }
                    .buttonStyle(.plain)

                    ForEach(store.groupPath(to: group.id), id: \.id) { item in
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8))
                            .foregroundStyle(.tertiary)
                        Button(item.name) {
                            store.currentGroupID = item.id
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.system(size: 12))
            }

            Spacer()

            TextField(L("main.searchPlaceholder"), text: $searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)

            Toggle(L("main.starred"), isOn: $showingFavoritesOnly)
                .toggleStyle(.checkbox)

            Button {
                showingPreferences = true
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help(L("main.preferencesHelp"))
        }
        .padding(8)
    }

    // MARK: - Clip list

    @ViewBuilder
    private var clipList: some View {
        if filteredClips.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "tray")
                    .font(.system(size: 32))
                    .foregroundStyle(.secondary)
                Text(L("main.noClips"))
                    .font(.system(size: 14, weight: .medium))
                Text(L("main.noClips.hint"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(filteredClips, selection: $selection) { clip in
                MainClipRow(clip: clip, store: store)
                    .contextMenu {
                        ClipContextMenu(
                            clip: clip,
                            store: store,
                            options: options,
                            onPaste: { plainText in
                                onPaste(clip, PasteOptions(plainTextOnly: plainText))
                            },
                            onEdit: {},
                            onViewFull: {},
                            onPasteWithoutReordering: {
                                // Ditto's "Paste, Don't Change Clip Order":
                                // the clip is used but stays where it is.
                                onPaste(clip, PasteOptions(keepOrder: true))
                            }
                        )
                    }
            }
            .listStyle(.inset)
        }
    }
}

/// A group and its children in the sidebar tree.
struct GroupTreeRow: View {
    let node: GroupNode
    @ObservedObject var store: ClipStore
    var onRename: (Group) -> Void

    @State private var isExpanded = true

    var body: some View {
        if node.children.isEmpty {
            row
        } else {
            DisclosureGroup(isExpanded: $isExpanded) {
                ForEach(node.children) { child in
                    GroupTreeRow(node: child, store: store, onRename: onRename)
                }
            } label: {
                row
            }
        }
    }

    private var row: some View {
        HStack {
            Image(systemName: "folder")
                .foregroundStyle(.secondary)
            Text(node.group.name)
                .lineLimit(1)
            Spacer()
            Text("\(node.totalClipCount)")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .onTapGesture { store.enterGroup(node.group) }
        .contextMenu {
            Button(L("main.openGroup")) { store.enterGroup(node.group) }
            Button(L("main.newSubGroup")) {
                store.createGroup(name: "New Group", parentID: node.group.id)
            }
            Button(L("main.renameEllipsis")) { onRename(node.group) }
            Divider()
            Button(L("main.deleteGroup"), role: .destructive) { store.deleteGroup(node.group) }
        }
    }
}

/// A row in the main window's clip list.
struct MainClipRow: View {
    let clip: Clip
    @ObservedObject var store: ClipStore

    var body: some View {
        HStack(spacing: 8) {
            icon

            VStack(alignment: .leading, spacing: 2) {
                Text(clip.displayDescription)
                    .font(.system(size: 12))
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(clip.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)

                    if clip.isSticky {
                        Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(.orange)
                    }
                    if clip.isFavorite {
                        Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(.yellow)
                    }
                    if clip.pasteCount > 0 {
                        Text(L("main.pastedCount", clip.pasteCount))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    if let app = clip.sourceApp {
                        Text(L("main.fromApp", app))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            Button {
                store.toggleFavorite(clip)
            } label: {
                Image(systemName: clip.isFavorite ? "star.fill" : "star")
                    .foregroundStyle(clip.isFavorite ? .yellow : .secondary)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var icon: some View {
        switch clip.kind {
        case .image:
            if let data = clip.imageData, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 36, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            } else {
                Image(systemName: "photo")
            }
        case .files:
            Image(systemName: "doc.on.clipboard")
        case .richText:
            Image(systemName: "textformat")
        case .html:
            Image(systemName: "globe")
        case .text:
            Image(systemName: "text.alignleft")
        }
    }
}

/// Window controller for the main browser window.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let store: ClipStore
    private let options: Options
    var window: NSWindow?

    /// Called when the user picks a clip in the main window's list.
    var onPaste: (Clip, PasteOptions) -> Void = { _, _ in }

    init(store: ClipStore, options: Options) {
        self.store = store
        self.options = options
        super.init()
    }

    func showWindow(_ sender: Any?) {
        if window == nil {
            var view = MainWindowView(store: store, options: options)
            view.onPaste = { [weak self] clip, pasteOptions in
                self?.onPaste(clip, pasteOptions)
            }
            let hosting = NSHostingController(rootView: view)
            let win = NSWindow(contentViewController: hosting)
            win.title = L("main.title")
            win.setContentSize(NSSize(width: 960, height: 580))
            win.center()
            win.delegate = self
            win.isReleasedWhenClosed = false
            window = win
        }
        window?.makeKeyAndOrderFront(sender)
    }
}

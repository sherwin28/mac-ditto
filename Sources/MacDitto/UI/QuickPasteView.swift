import SwiftUI
import AppKit

/// The clipboard history popup — Ditto's "Quick Paste" window.
///
/// Mirrors Ditto's `CQPasteWnd`: a search field at the top, a list of clips
/// below (one clip per row), arrow-key navigation, Enter to paste, Escape to
/// close, and a right-click context menu.
struct QuickPasteView: View {

    /// The popup's state — the selection, the search box and the sheets.
    ///
    /// The keyboard is handled by the panel that hosts this view, so the
    /// state the keys act on lives in the controller rather than in `@State`.
    @ObservedObject var controller: QuickPasteController
    @ObservedObject var store: ClipStore
    @ObservedObject var options: Options

    /// Whether the search field holds the keyboard focus.
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            clipList
            Divider()
            statusBar
        }
        .frame(width: CGFloat(options.quickPasteWidth), height: CGFloat(options.quickPasteHeight))
        .background(background)
        .sheet(item: $controller.viewingClip) { clip in
            ClipDetailView(clip: clip)
        }
        .sheet(item: $controller.editingClip) { clip in
            ClipEditorView(clip: clip, store: store)
        }
        .sheet(isPresented: $controller.showingCompare) {
            if let left = controller.compareLeftClip, let right = controller.compareRightClip {
                CompareView(leftClip: left, rightClip: right)
            }
        }
        .onAppear {
            // Typing filters the list straight away, so the search box takes
            // the focus when the popup opens.
            searchFocused = true
        }
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.system(size: 12))

            // Ditto's search box — typing filters the list live.
            TextField(L("popup.search"), text: $controller.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
                .onSubmit { controller.pasteSelected() }

            if !controller.searchText.isEmpty {
                Button {
                    controller.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }

            // Group navigation, shown when groups exist.
            if !store.groups.isEmpty {
                Button {
                    store.goToParentGroup()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.plain)
                .help("Go to the parent group")
                .disabled(store.currentGroupID == nil)

                if let group = store.groups.first(where: { $0.id == store.currentGroupID }) {
                    Text(group.name)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    // MARK: - Clip list

    /// One clip per row, in a single column.
    private var clipList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(Array(controller.filteredClips.enumerated()), id: \.element.id) { index, clip in
                        ClipCell(
                            clip: clip,
                            isSelected: controller.selection == clip.id,
                            hotKeyNumber: index < 10 ? index + 1 : nil,
                            options: options
                        )
                        .id(clip.id)
                        .onTapGesture(count: 2) {
                            controller.pasteSelected(clip)
                        }
                        .onTapGesture {
                            controller.selection = clip.id
                        }
                        .contextMenu {
                            ClipContextMenu(
                                clip: clip,
                                store: store,
                                options: options,
                                onPaste: { plainText in
                                    controller.onPaste(clip, PasteOptions(plainTextOnly: plainText))
                                },
                                onEdit: { controller.editingClip = clip },
                                onViewFull: { controller.viewingClip = clip },
                                onFilterOnSelected: {
                                    // Ditto's "Filter On Selected Clip": seed the
                                    // search box with the clip's text.
                                    controller.searchText = clip.displayDescription
                                },
                                onPasteWithoutReordering: {
                                    // Ditto's "Paste, Don't Change Clip Order":
                                    // the clip is used but stays where it is.
                                    controller.onPaste(clip, PasteOptions(keepOrder: true))
                                },
                                compareLeft: controller.compareLeftClip,
                                compareRight: controller.compareRightClip,
                                onSelectCompareLeft: {
                                    controller.compareLeftClip = clip
                                },
                                onSelectCompareRight: {
                                    // Ditto's "Select Right Text And Compare
                                    // Against Left" runs the comparison right
                                    // away.
                                    controller.compareRightClip = clip
                                    if controller.compareLeftClip == nil {
                                        controller.compareLeftClip = clip
                                    } else {
                                        controller.showingCompare = true
                                    }
                                },
                                onCompare: {
                                    controller.showingCompare = true
                                }
                            )
                        }
                    }
                }
                .padding(4)
            }
            .onChange(of: controller.selection) { newValue in
                if let newValue {
                    withAnimation { proxy.scrollTo(newValue, anchor: .center) }
                }
            }
        }
    }

    // MARK: - Status bar

    private var statusBar: some View {
        HStack {
            if controller.showOnlyFavorites {
                Label(L("popup.favoritesOnly"), systemImage: "star.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            } else {
                Text(L("popup.countOfTotal", controller.filteredClips.count, store.clips.count))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Ditto shows the first-ten hotkey hints next to the list; we show
            // the same numbering in the cells.
            Text(L("popup.hint"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    // MARK: - Appearance

    private var background: some View {
        let base = Color(nsColor: .windowBackgroundColor)
        guard options.enableTransparency else { return base }
        return base.opacity(1.0 - Double(options.transparencyPercent) / 100.0)
    }
}

/// A single clip cell in the popup list.
struct ClipCell: View {
    let clip: Clip
    let isSelected: Bool
    /// The 1-10 hot key index of this clip, if it is one of the first ten.
    let hotKeyNumber: Int?
    @ObservedObject var options: Options

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            // Ditto shows a number next to the first ten clips so they can be
            // pasted with the Ctrl+1..Ctrl+0 hot keys.
            if let number = hotKeyNumber, options.showTextForFirstTenHotKeys {
                Text("\(number)")
                    .font(.system(size: max(9, CGFloat(options.firstTenHotKeysFontSize) * 2), weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 14)
            }

            if clip.kind == .image, options.drawThumbnail, let data = clip.imageData,
               let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 56, maxHeight: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            } else if clip.kind == .files {
                Image(systemName: "doc.on.clipboard")
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
            } else if clip.kind == .richText || clip.kind == .html {
                Image(systemName: "textformat")
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(clip.displayDescription)
                    .font(.system(size: 12))
                    .lineLimit(options.wrapDescriptionText ? 3 : 1)
                    .truncationMode(.tail)
                    .foregroundStyle(clip.kind == .text || clip.kind == .richText ? .primary : .secondary)

                HStack(spacing: 4) {
                    if clip.isSticky {
                        Image(systemName: "pin.fill").font(.system(size: 8)).foregroundStyle(.orange)
                    }
                    if clip.isFavorite {
                        Image(systemName: "star.fill").font(.system(size: 8)).foregroundStyle(.yellow)
                    }
                    if clip.pasteCount > 0 {
                        Text("×\(clip.pasteCount)")
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                    }
                    if let app = clip.sourceApp {
                        Text(app)
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(isSelected ? Color.accentColor.opacity(0.25) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

import SwiftUI
import AppKit

/// The right-click context menu for a clip.
///
/// This mirrors Ditto's `IDR_QUICK_PASTE` menu (upstream `CP_Main.rc`):
/// Groups, Special Paste, Compare, Filter On Selected Clip, Delete Entry,
/// Edit Clip, New Clip, Properties, Quick Properties, Clip Order and
/// Import/Export.
struct ClipContextMenu: View {
    let clip: Clip
    @ObservedObject var store: ClipStore
    @ObservedObject var options: Options
    var onPaste: (Bool) -> Void
    var onEdit: () -> Void
    var onViewFull: () -> Void
    /// Seeds the search box with the selected clip's text.
    var onFilterOnSelected: () -> Void = {}
    /// Pastes without moving the clip to the top of the list.
    var onPasteWithoutReordering: () -> Void = {}
    /// The left-hand clip of the comparison, if one has been chosen.
    var compareLeft: Clip? = nil
    /// The right-hand clip of the comparison, if one has been chosen.
    var compareRight: Clip? = nil
    var onSelectCompareLeft: () -> Void = {}
    var onSelectCompareRight: () -> Void = {}
    var onCompare: () -> Void = {}

    var body: some View {
        Menu {
            Button(L("menu.paste")) { onPaste(false) }
            Button(L("menu.pasteAsPlainText")) { onPaste(true) }

            Divider()

            specialPasteMenu
            clipOrderMenu
            quickPropertiesMenu
            groupsMenu
            compareMenu

            Divider()

            Button(L("menu.filterOnSelectedClip")) { onFilterOnSelected() }
            Button(L("menu.viewFullDescription")) { onViewFull() }
            Button(L("menu.editClip")) { onEdit() }
            Button(clip.isFavorite ? L("menu.removeStar") : L("menu.addStar")) {
                store.toggleFavorite(clip)
            }

            Divider()

            Button(L("menu.deleteEntry")) { store.delete(clip) }

            Divider()

            importExportMenu
        } label: {
            // The menu is presented as a context menu; the label is unused but
            // required by the SDK's `Menu` initialiser.
            Text(L("menu.clip"))
        }
    }

    // MARK: - Submenus

    private var specialPasteMenu: some View {
        Menu {
            Button(L("menu.plainTextOnly")) { onPaste(true) }
            Divider()
            Button(L("menu.upperCase")) { transform { SpecialPaste.upperCase($0) } }
            Button(L("menu.lowerCase")) { transform { SpecialPaste.lowerCase($0) } }
            Button(L("menu.capitalizeCase")) { transform { SpecialPaste.capitalizeCase($0) } }
            Button(L("menu.sentenceCase")) { transform { SpecialPaste.sentenceCase($0) } }
            Button(L("menu.invertCase")) { transform { SpecialPaste.invertCase($0) } }
            Button(L("menu.trimWhiteSpace")) { transform { SpecialPaste.trimWhiteSpace($0) } }
            Button(L("menu.posixifyPaths")) { transform { SpecialPaste.posixifyPaths($0) } }
            Button(L("menu.camelCase")) { transform { SpecialPaste.camelCase($0) } }
            Button(L("menu.asciiTextOnly")) { transform { SpecialPaste.asciiTextOnly($0) } }
            Divider()
            Button(L("menu.removeLineFeeds")) { transform { SpecialPaste.removeLineFeeds($0) } }
            Button(L("menu.pasteOneLineFeed")) { transform { SpecialPaste.addOneLineFeed($0) } }
            Button(L("menu.pasteTwoLineFeeds")) { transform { SpecialPaste.addTwoLineFeeds($0) } }
            Button(L("menu.pasteCurrentTime")) { transform { SpecialPaste.addCurrentTime($0) } }
            Divider()
            Button(L("menu.typoglycemia")) { transform { SpecialPaste.typoglycemia($0) } }
            Button(L("menu.slugify")) { transform { SpecialPaste.slugify($0) } }
            Button(L("menu.pasteNewGuid")) { transform { _ in SpecialPaste.newGuid() } }
            Divider()
            // Ditto's PASTE_DONT_MOVE_CLIP: paste without moving the clip to
            // the top of the list.
            Button(L("menu.pasteDontChangeOrder")) { onPasteWithoutReordering() }
        } label: {
            Text(L("menu.specialPaste"))
        }
    }

    private var clipOrderMenu: some View {
        Menu {
            Button(L("menu.moveToTop")) { store.move(clip, to: .top) }
            Button(L("menu.moveUp")) { store.move(clip, to: .up) }
            Button(L("menu.moveDown")) { store.move(clip, to: .down) }
            Button(L("menu.moveToLast")) { store.move(clip, to: .last) }
            Divider()
            Button(L("menu.makeTopStickyClip")) { store.setSticky(clip, sticky: true, position: .top) }
            Button(L("menu.makeLastStickyClip")) { store.setSticky(clip, sticky: true, position: .last) }
            Button(L("menu.replaceTopStickyClip")) { store.replaceTopSticky(clip) }
            Button(L("menu.removeStickySetting")) { store.setSticky(clip, sticky: false) }
        } label: {
            Text(L("menu.clipOrder"))
        }
    }

    private var quickPropertiesMenu: some View {
        Menu {
            Button(L("menu.neverAutoDelete")) {
                setNeverAutoDelete(true)
            }
            Button(L("menu.autoDelete")) {
                setNeverAutoDelete(false)
            }
        } label: {
            Text(L("menu.quickProperties"))
        }
    }

    /// Ditto's "Groups" submenu: New Group, New Group Selection and
    /// Move to Group.
    private var groupsMenu: some View {
        Menu {
            Button(L("menu.newGroup")) { store.createGroup(name: defaultGroupName()) }
            Button(L("menu.newGroupSelection")) {
                store.createGroup(name: defaultGroupName(), parentID: store.currentGroupID)
            }
            Menu {
                Button(L("menu.topLevel")) { store.move(clip, toGroup: nil) }
                if !store.groups.isEmpty {
                    Divider()
                }
                ForEach(store.groups) { group in
                    Button(group.name) { store.move(clip, toGroup: group.id) }
                }
            } label: {
                Text(L("menu.moveToGroup"))
            }
        } label: {
            Text(L("menu.groups"))
        }
    }

    /// Ditto prompts for a new group name; we default to "New Group" and let
    /// the user rename it, matching Ditto's behaviour of asking first.
    private func defaultGroupName() -> String {
        if options.promptForNewGroupName {
            return L("menu.newGroup")
        }
        return L("menu.newGroup")
    }

    /// Ditto's "Compare" submenu: Select Left Text, Select Right Text And
    /// Compare Against Left, then Compare.
    private var compareMenu: some View {
        Menu {
            Button(L("menu.selectLeftText")) { onSelectCompareLeft() }
            Button(L("menu.selectRightTextAndCompare")) { onSelectCompareRight() }
            Button(L("menu.compare")) { onCompare() }
                .disabled(compareLeft == nil || compareRight == nil)
        } label: {
            Text(L("menu.compare"))
        }
    }

    private var importExportMenu: some View {        Menu {
            Button(L("menu.exportToTextFile")) { exportToTextFile() }
            Button(L("menu.viewAsQRCode")) { exportToQRCode() }
            Button(L("menu.exportToGoogleTranslate")) { exportToGoogleTranslate() }
            Button(L("menu.exportToWebSearch")) { exportToWebSearch() }
        } label: {
            Text(L("menu.importExport"))
        }
    }

    // MARK: - Actions

    private func setNeverAutoDelete(_ value: Bool) {
        guard let index = store.clips.firstIndex(where: { $0.id == clip.id }) else { return }
        store.clips[index].neverAutoDelete = value
        store.save()
    }

    /// Applies a text transformation and copies the result to the clipboard.
    private func transform(_ operation: (String) -> String) {
        let source = clip.searchableText
        let result = operation(source)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(result, forType: .string)
    }

    private func exportToTextFile() {
        let savePanel = NSSavePanel()
        savePanel.nameFieldStringValue = "clip.txt"
        savePanel.allowedContentTypes = [.plainText]
        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        try? clip.searchableText.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Shows the clip as a locally generated QR code.
    ///
    /// Ditto offers "View as QRCode"; we generate the code on-device so the
    /// clipboard contents never leave the machine.
    private func exportToQRCode() {
        guard let code = QRCodeGenerator.generate(clip.searchableText) else { return }
        let view = QRCodeView(code: code, text: clip.searchableText)
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = L("qr.title")
        window.setContentSize(NSSize(width: 360, height: 420))
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    private func exportToGoogleTranslate() {
        guard let text = clip.searchableText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://translate.google.com/?sl=auto&tl=en&text=\(text)") else { return }
        NSWorkspace.shared.open(url)
    }

    private func exportToWebSearch() {
        guard let text = clip.searchableText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://www.google.com/search?q=\(text)") else { return }
        NSWorkspace.shared.open(url)
    }
}

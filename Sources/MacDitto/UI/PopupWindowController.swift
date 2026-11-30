import SwiftUI
import AppKit

/// Hosts the quick-paste popup in a borderless, floating panel that appears
/// near the mouse cursor — matching Ditto's behaviour of opening the list
/// where the pointer is.
@MainActor
final class PopupWindowController: NSObject, NSWindowDelegate {

    private let store: ClipStore
    private let options: Options
    private let hotKeys: GlobalHotKeyManager
    private let onPaste: (Clip, PasteOptions) -> Void
    private let onDismiss: () -> Void

    /// The popup's state. It outlives the panel, so the selection and the
    /// search box keep their values across a close and a reopen.
    private let controller: QuickPasteController

    private var panel: NSPanel?
    private var hostingView: NSHostingView<QuickPasteView>?
    /// Watches for clicks outside the popup, which close it.
    private var clickMonitor: Any?
    /// Set while the panel is being closed, to break the close/dismiss loop.
    private var isHiding = false

    init(
        store: ClipStore,
        options: Options,
        hotKeys: GlobalHotKeyManager,
        onPaste: @escaping (Clip, PasteOptions) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.store = store
        self.options = options
        self.hotKeys = hotKeys
        self.onPaste = onPaste
        self.onDismiss = onDismiss
        self.controller = QuickPasteController(store: store, options: options)
        super.init()

        controller.onPaste = { [weak self] clip, pasteOptions in
            self?.onPaste(clip, pasteOptions)
        }
        controller.onDismiss = { [weak self] in
            self?.onDismiss()
        }
    }

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    /// The popup's state, shared with the keyboard handling.
    var quickPasteController: QuickPasteController {
        controller
    }


    // MARK: - Show / hide

    func show() {
        let panel = makePanel()
        self.panel = panel

        positionPanel(panel)

        // Start from a clean list, the way Ditto does: the search box is
        // emptied (unless the user asked to keep it) and the newest clip is
        // selected, so Enter pastes it straight away.
        if !options.maintainSearchView {
            controller.searchText = ""
        }
        controller.selectFirstMatch()

        // The panel does not take the focus away from the application the
        // user is working in — Ditto's popup does not either. The keyboard
        // therefore comes from the global event tap, which sees the keys no
        // matter which application is in front.
        panel.orderFrontRegardless()

        startKeyInterceptor()
        startClickMonitor()
    }

    func hide() {
        // Guard against re-entrancy: closing the panel triggers
        // `windowWillClose`, which calls back into `hide`.
        guard !isHiding else { return }
        isHiding = true
        defer { isHiding = false }

        stopKeyInterceptor()
        stopClickMonitor()

        panel?.orderOut(nil)
        panel?.close()
        panel = nil
        hostingView = nil
    }

    // MARK: - Panel setup

    private func makePanel() -> NSPanel {
        let view = QuickPasteView(
            controller: controller,
            store: store,
            options: options
        )

        let hosting = NSHostingView(rootView: view)
        hostingView = hosting

        let panel = NSPanel(
            contentRect: NSRect(
                x: 0, y: 0,
                width: CGFloat(options.quickPasteWidth),
                height: CGFloat(options.quickPasteHeight)
            ),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.contentView = hosting
        panel.title = "MacDitto"
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.becomesKeyOnlyIfNeeded = false
        panel.delegate = self
        panel.animationBehavior = .utilityWindow

        if options.alwaysOnTop {
            panel.level = .statusBar
        }

        return panel
    }

    /// Positions the panel at the mouse cursor, keeping it fully on screen.
    private func positionPanel(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation

        let size = NSSize(
            width: CGFloat(options.quickPasteWidth),
            height: CGFloat(options.quickPasteHeight)
        )

        var origin: NSPoint

        if options.centerWindowBelowCursorOrCaret {
            origin = NSPoint(
                x: mouse.x - size.width / 2,
                y: mouse.y - size.height - 12
            )
        } else {
            origin = NSPoint(x: mouse.x, y: mouse.y - size.height)
        }

        if options.ensureEntireWindowCanBeSeen {
            let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
                ?? NSScreen.main
            let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

            origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
            origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
        }

        panel.setFrameOrigin(origin)
    }

    // MARK: - Keyboard

    /// Lets the popup read the keys that no global shortcut claimed.
    private func startKeyInterceptor() {
        hotKeys.keyInterceptor = { [weak controller] event in
            guard let controller else { return false }
            guard let nsevent = NSEvent(cgEvent: event) else { return false }
            return controller.handleKey(nsevent)
        }
    }

    private func stopKeyInterceptor() {
        hotKeys.keyInterceptor = nil
    }

    // MARK: - Focus loss

    /// Closes the popup when the user clicks somewhere else on the screen.
    ///
    /// The panel does not hold the focus — it never takes it away from the
    /// application the user is working in — so the click is what tells us
    /// that the popup is not wanted any more. The click itself is not
    /// swallowed: it still reaches the application underneath.
    private func startClickMonitor() {
        stopClickMonitor()

        clickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            guard let self, self.isVisible else { return }
            // A sheet belongs to the popup — clicking there is part of using
            // it, and the sheet may reach outside the panel.
            guard !self.controller.hasOpenSheet else { return }
            self.onDismiss()
        }
    }

    private func stopClickMonitor() {
        if let clickMonitor {
            NSEvent.removeMonitor(clickMonitor)
            self.clickMonitor = nil
        }
    }

    // MARK: - Actions

    func toggleFavoritesOnly() {
        controller.toggleFavoritesOnly()
    }

    func toggleFavoriteOnSelection() {
        controller.toggleFavoriteOnSelection()
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        // When the panel is closed programmatically the dismissal has already
        // been handled, so don't call back into it again.
        guard !isHiding else { return }
        isHiding = true
        defer { isHiding = false }
        onDismiss()
    }
}

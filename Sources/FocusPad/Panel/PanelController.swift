import AppKit
import FocusPadKit
import SwiftUI

/// Owns the floating panel window: frame persistence, show/hide, edge resizing, and the
/// drawer that slides out beside the panel (left or right, whichever has room).
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let model: AppModel
    let panel: FocusPanel
    private let hosting: NSHostingView<AnyView>

    private static let frameKey = "PanelFrame"
    private static let frameVersionKey = "PanelFrameVersion"

    /// The panel frame before a drawer expanded the window, and the expanded frame itself.
    /// Both let Close restore the panel exactly, even if the window was dragged meanwhile.
    private var panelFrameBeforeDrawer: NSRect?
    private var expandedFrame: NSRect?

    /// Snapshot and test runs keep their hands off the real user's saved frame.
    private static var usesIsolatedDefaults: Bool {
        let env = ProcessInfo.processInfo.environment
        return (env["APP_SNAPSHOT"]?.isEmpty == false) || ProcessInfo.processInfo.arguments.contains("--support-dir")
    }

    init(model: AppModel) {
        self.model = model
        let rect = NSRect(origin: .zero, size: Layout.defaultPanelSize)
        self.panel = FocusPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered, defer: false)
        self.hosting = NSHostingView(rootView: AnyView(PanelRootView().environment(model)))
        super.init()
        configurePanel()
        panel.setFrame(restoredFrame(), display: false)
        panel.delegate = self
        panel.onEscape = { [weak self] in self?.handleEscape() }
        panel.onResizeEnd = { [weak self] in self?.saveFrame() }
        model.onDrawerRequest = { [weak self] kind in self?.handleDrawerRequest(kind) }
        model.onHideRequest = { [weak self] in self?.hidePanel() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(handlePanelResizeEnded), name: .panelResizeEnded, object: nil)
    }

    /// The corner grip finished a drag: remember the new panel frame.
    @objc private func handlePanelResizeEnded() {
        if model.drawer == nil { saveFrame() }
    }

    // MARK: Setup

    private func configurePanel() {
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        // Moving the panel by its background is handled by `WindowDragGesture` on the SwiftUI
        // backgrounds: `isMovableByWindowBackground` is ignored for SwiftUI-hosted panels here.
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.acceptsMouseMovedEvents = true
        panel.animationBehavior = .none
        panel.isRestorable = false
        panel.title = "FocusPad"
        panel.minSize = Layout.minPanelSize

        hosting.frame = NSRect(origin: .zero, size: Layout.defaultPanelSize)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
    }

    // MARK: Frame

    private func restoredFrame() -> NSRect {
        guard !Self.usesIsolatedDefaults,
              UserDefaults.standard.integer(forKey: Self.frameVersionKey) == Layout.frameVersion,
              let saved = UserDefaults.standard.string(forKey: Self.frameKey)
        else { return defaultFrame() }
        let frame = NSRectFromString(saved)
        guard frame.width >= Layout.minPanelSize.width,
              frame.height >= Layout.minPanelSize.height,
              isOnSomeScreen(frame)
        else { return defaultFrame() }
        return frame
    }

    private func defaultFrame() -> NSRect {
        let size = Layout.defaultPanelSize
        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(
            x: visible.maxX - size.width - Space.xl,
            y: visible.maxY - size.height - Space.xl,
            width: size.width, height: size.height)
    }

    private func isOnSomeScreen(_ frame: NSRect) -> Bool {
        NSScreen.screens.contains { screen in
            let overlap = screen.visibleFrame.intersection(frame)
            return overlap.width >= 120 && overlap.height >= 120
        }
    }

    /// Saves the panel frame while no drawer is open (the drawer frame includes the drawer).
    private func saveFrame() {
        guard model.drawer == nil, !Self.usesIsolatedDefaults else { return }
        UserDefaults.standard.set(NSStringFromRect(panel.frame), forKey: Self.frameKey)
        UserDefaults.standard.set(Layout.frameVersion, forKey: Self.frameVersionKey)
    }

    // MARK: Show and hide

    func showPanel() {
        if !isOnSomeScreen(panel.frame) { panel.setFrame(defaultFrame(), display: false) }
        panel.makeKeyAndOrderFront(nil)
        // The panel opens calm: nothing is focused until the person clicks a field.
        panel.makeFirstResponder(nil)
    }

    func hidePanel() {
        if model.drawer != nil { closeDrawer() }
        model.flushPendingEdits()
        saveFrame()
        panel.orderOut(nil)
    }

    @objc func togglePanel() {
        if panel.isVisible { hidePanel() } else { showPanel() }
    }

    private func handleEscape() {
        if model.drawer != nil {
            closeDrawer()
        } else {
            hidePanel()
        }
    }

    // MARK: Drawers

    /// Same shortcut or button toggles the drawer; another drawer switches in place.
    func handleDrawerRequest(_ kind: AppModel.Drawer) {
        if !panel.isVisible { showPanel() }
        if model.drawer == kind {
            closeDrawer()
        } else if model.drawer != nil {
            if kind == .insights { model.showToday() }
            model.copiedSummary = false
            withAnimation(Motion.animation(Motion.drawer, reduceMotion: reduceMotion)) {
                model.drawer = kind
            }
        } else {
            openDrawer(kind)
        }
    }

    private func openDrawer(_ kind: AppModel.Drawer) {
        let frame = panel.frame
        let visible = (panel.screen ?? NSScreen.main)?.visibleFrame ?? frame
        let drawerWidth = Layout.drawerWidth
        let rightRoom = visible.maxX - frame.maxX
        let leftRoom = frame.minX - visible.minX

        let side: AppModel.DrawerSide
        if rightRoom >= drawerWidth + Space.sm {
            side = .right
        } else if leftRoom >= drawerWidth + Space.sm {
            side = .left
        } else {
            side = rightRoom >= leftRoom ? .right : .left
        }

        if kind == .insights { model.showToday() }
        model.copiedSummary = false
        model.drawerSide = side
        panel.allowsEdgeResize = false

        var expanded = frame
        expanded.size.width = frame.width + drawerWidth
        if side == .left { expanded.origin.x = frame.minX - drawerWidth }
        // A drawer needs room for its chart and a few rows. The panel keeps its top edge.
        if expanded.height < Layout.drawerMinHeight {
            let extra = Layout.drawerMinHeight - expanded.height
            expanded.size.height += extra
            expanded.origin.y -= extra
        }
        panelFrameBeforeDrawer = frame
        expandedFrame = expanded

        withAnimation(Motion.animation(Motion.drawer, reduceMotion: reduceMotion)) {
            model.drawer = kind
        }
        panel.setFrame(expanded, display: true)
    }

    func closeDrawer() {
        guard model.drawer != nil else { return }
        var restored = panelFrameBeforeDrawer ?? panel.frame
        if let expandedFrame {
            // If the window was dragged while the drawer was open, carry that movement over.
            restored.origin.x += panel.frame.minX - expandedFrame.minX
            restored.origin.y += panel.frame.minY - expandedFrame.minY
        }
        panelFrameBeforeDrawer = nil
        expandedFrame = nil

        withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
            model.drawer = nil
        }
        panel.setFrame(restored, display: true)
        panel.allowsEdgeResize = true
        saveFrame()
    }

    private var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    // MARK: Snapshot support

    /// Closes any drawer, puts the panel at its default size and position, and shows it focused.
    func prepareForSnapshot() {
        if model.drawer != nil {
            model.drawer = nil
            panel.allowsEdgeResize = true
            panelFrameBeforeDrawer = nil
            expandedFrame = nil
        }
        let previous = NSAnimationContext.current.duration
        NSAnimationContext.current.duration = 0
        panel.setFrame(defaultFrame(), display: false)
        NSAnimationContext.current.duration = previous
        showPanel()
    }

    // MARK: NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        if model.drawer == nil { saveFrame() }
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        if model.drawer == nil { saveFrame() }
    }
}

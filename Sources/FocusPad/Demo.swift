import AppKit
import FocusPadKit
import SwiftUI

/// Demo mode for recording the README animation. Never used in normal runs.
///   APP_DEMO=1 FocusPad --support-dir /tmp/FocusPad-demo
/// Puts a plain dark backdrop over the desktop (so the recording shows only FocusPad),
/// loads sample data, then plays a short scripted session: start the timer, log an
/// interruption, open the Sessions drawer, switch to Insights, close it, pause. Quits.
@MainActor
enum Demo {
    static var requested: Bool {
        ProcessInfo.processInfo.environment["APP_DEMO"] == "1"
            && CommandLine.arguments.contains("--support-dir")
    }

    private static var backdrop: NSWindow?

    /// Starts the scripted demo when requested. Returns true when the app should not open normally.
    static func runIfRequested(model: AppModel, controller: PanelController) -> Bool {
        guard requested else { return false }
        Task { @MainActor in
            await run(model: model, controller: controller)
            NSApp.terminate(nil)
        }
        return true
    }

    private static func run(model: AppModel, controller: PanelController) async {
        showBackdrop()
        // Load the sample data before the panel first appears, so the recording opens on a
        // steady paused panel instead of a content swap.
        let fixture = Snapshot.demoFixture(pausedAt: 12 * 60 + 20)
        model.loadForTesting(state: fixture.state, notes: fixture.notes, sessions: fixture.sessions)
        model.isFormatBarVisible = false
        model.copiedSummary = false
        controller.prepareForSnapshot()
        try? await Task.sleep(for: .milliseconds(1_000))

        model.toggleTimer() // start: the clock turns coral and the top edge fills
        try? await Task.sleep(for: .milliseconds(1_900))

        model.logInterruption() // soft tick + the mustard badge appears
        try? await Task.sleep(for: .milliseconds(1_200))

        controller.handleDrawerRequest(.sessions) // the drawer slides out beside the panel
        try? await Task.sleep(for: .milliseconds(1_800))

        controller.handleDrawerRequest(.insights) // switch to Insights in place
        try? await Task.sleep(for: .milliseconds(2_400))

        controller.handleDrawerRequest(.insights) // close; the panel is alone again
        try? await Task.sleep(for: .milliseconds(1_100))

        model.toggleTimer() // pause
        try? await Task.sleep(for: .milliseconds(700))
    }

    /// A plain warm-charcoal backdrop above other apps but below the panel, so the recording
    /// never shows the desktop or other windows. Demo runs only.
    private static func showBackdrop() {
        guard let screen = NSScreen.main else { return }
        let window = NSWindow(
            contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = true
        window.backgroundColor = NSColor(hex: 0x151413)
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.hasShadow = false

        let view = NSView(frame: screen.frame)
        view.wantsLayer = true
        if let layer = view.layer {
            let gradient = CAGradientLayer()
            gradient.frame = view.bounds
            gradient.colors = [NSColor(hex: 0x242220).cgColor, NSColor(hex: 0x121110).cgColor]
            gradient.startPoint = CGPoint(x: 0.5, y: 1)
            gradient.endPoint = CGPoint(x: 0.5, y: 0)
            layer.addSublayer(gradient)
        }
        window.contentView = view
        window.orderFrontRegardless()
        backdrop = window
    }
}

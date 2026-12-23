import AppKit
import Carbon.HIToolbox
import FocusPadKit
import SwiftUI

@main
@MainActor
enum FocusPadMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        // NSApplication does not retain its delegate; keep it alive for the process lifetime.
        AppDelegate.retained = delegate
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var retained: AppDelegate?

    /// Posted by a second copy of the app so the running copy shows its panel instead.
    private static let showNotification = Notification.Name("com.smmadhu.focuspad.show")

    private(set) var model: AppModel!
    private(set) var controller: PanelController!
    private var menuBar: MenuBarController!
    private var hotKey: GlobalHotKey?
    private var pidURL: URL?
    private var showObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        let supportDir = FocusStore.supportDir(arguments: args)
        let store = FocusStore(supportDir: supportDir)

        // Single instance (real data folder only): a second copy pokes the running one and quits.
        if !SelfTest.requested, !Snapshot.requested, !args.contains("--support-dir") {
            let pidFile = store.pidURL
            if let text = try? String(contentsOf: pidFile, encoding: .utf8),
               let other = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)),
               other != getpid(), kill(other, 0) == 0 {
                DistributedNotificationCenter.default().postNotificationName(
                    Self.showNotification, object: nil, userInfo: nil, deliverImmediately: true)
                exit(0)
            }
            try? "\(getpid())".write(to: pidFile, atomically: true, encoding: .utf8)
            pidURL = pidFile
            showObserver = DistributedNotificationCenter.default().addObserver(
                forName: Self.showNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.controller.showPanel()
                }
            }
        }

        let model = AppModel(store: store)
        self.model = model
        let controller = PanelController(model: model)
        self.controller = controller
        let menuBar = MenuBarController(model: model, controller: controller)
        self.menuBar = menuBar
        model.onStateChanged = { [weak menuBar] in menuBar?.refresh() }
        model.onTemplatesChanged = { [weak menuBar] in menuBar?.rebuildTemplates() }

        installMainMenu()
        hotKey = GlobalHotKey(keyCode: UInt32(kVK_ANSI_F), modifiers: UInt32(controlKey | optionKey))
        GlobalHotKey.onPress { [weak controller] in
            controller?.togglePanel()
        }

        model.startTicking()
        menuBar.refresh()

        if SelfTest.requested {
            SelfTest.runIfRequested(model: model, controller: controller, menuBar: menuBar)
            return
        }
        if Snapshot.requested {
            Snapshot.runIfRequested(model: model, controller: controller)
            return
        }
        if Demo.runIfRequested(model: model, controller: controller) {
            return
        }
        if args.contains("--notes") {
            controller.handleDrawerRequest(.sessions)
        } else if args.contains("--stats") {
            controller.handleDrawerRequest(.insights)
        } else if !args.contains("--hidden") {
            controller.showPanel()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.prepareForTermination()
        if let showObserver {
            DistributedNotificationCenter.default().removeObserver(showObserver)
        }
        if let pidURL,
           let text = try? String(contentsOf: pidURL, encoding: .utf8),
           pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)) == getpid() {
            try? FileManager.default.removeItem(at: pidURL)
        }
        if SelfTest.requested { exit(SelfTest.exitCode) }
    }

    // MARK: Main menu (key equivalents while the panel is key)

    private func installMainMenu() {
        let main = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(makeItem("Hide FocusPad", #selector(hidePanelAction), "w"))
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit FocusPad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // Session menu
        let sessionItem = NSMenuItem()
        main.addItem(sessionItem)
        let sessionMenu = NSMenu(title: "Session")
        sessionItem.submenu = sessionMenu
        sessionMenu.addItem(makeItem("Start or Pause", #selector(toggleTimerAction), "\r"))
        sessionMenu.addItem(makeItem("Reset Session", #selector(resetSessionAction), "r"))
        sessionMenu.addItem(makeItem("Log Interruption", #selector(logInterruptionAction), "i"))
        sessionMenu.addItem(.separator())
        sessionMenu.addItem(makeItem("Save Note", #selector(saveNoteAction), "s"))
        sessionMenu.addItem(makeItem("New Session", #selector(newSessionAction), "N"))
        sessionMenu.addItem(.separator())
        sessionMenu.addItem(makeItem("Sessions List", #selector(sessionsListAction), "p"))
        sessionMenu.addItem(makeItem("Insights", #selector(insightsAction), "h"))
        sessionMenu.addItem(.separator())
        let formatBar = makeItem("Format Bar", #selector(toggleFormatBarAction), ",")
        formatBar.keyEquivalentModifierMask = [.command, .option]
        sessionMenu.addItem(formatBar)

        // Format menu
        let formatItem = NSMenuItem()
        main.addItem(formatItem)
        let formatMenu = NSMenu(title: "Format")
        formatItem.submenu = formatMenu
        formatMenu.addItem(makeItem("Heading", #selector(formatHeadingAction), ""))
        formatMenu.addItem(makeItem("Bold", #selector(formatBoldAction), ""))
        formatMenu.addItem(makeItem("Italic", #selector(formatItalicAction), ""))
        formatMenu.addItem(makeItem("Strikethrough", #selector(formatStrikethroughAction), ""))
        formatMenu.addItem(makeItem("Code", #selector(formatCodeAction), ""))
        formatMenu.addItem(.separator())
        let bullet = makeItem("Bullet List", #selector(formatBulletAction), "8")
        bullet.keyEquivalentModifierMask = [.command, .shift]
        formatMenu.addItem(bullet)
        let numbered = makeItem("Numbered List", #selector(formatNumberedAction), "7")
        numbered.keyEquivalentModifierMask = [.command, .shift]
        formatMenu.addItem(numbered)
        let checklist = makeItem("Checklist", #selector(formatChecklistAction), "9")
        checklist.keyEquivalentModifierMask = [.command, .shift]
        formatMenu.addItem(checklist)

        // Edit menu (nil target: goes to the text view being edited)
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = main
    }

    private func makeItem(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    // MARK: Menu actions

    @objc private func hidePanelAction() {
        controller.hidePanel()
    }

    @objc private func toggleTimerAction() {
        model.toggleTimer()
        menuBar.refresh()
    }

    @objc private func resetSessionAction() {
        model.resetSession()
        menuBar.refresh()
    }

    @objc private func logInterruptionAction() {
        model.logInterruption()
    }

    @objc private func saveNoteAction() {
        model.saveExplicitly()
    }

    @objc private func newSessionAction() {
        model.newSession()
        menuBar.refresh()
    }

    @objc private func sessionsListAction() {
        controller.handleDrawerRequest(.sessions)
    }

    @objc private func insightsAction() {
        controller.handleDrawerRequest(.insights)
    }

    @objc private func toggleFormatBarAction() {
        model.toggleFormatBar()
    }

    @objc private func formatHeadingAction() { model.formatHeading() }
    @objc private func formatBoldAction() { model.formatInline("**") }
    @objc private func formatItalicAction() { model.formatInline("*") }
    @objc private func formatStrikethroughAction() { model.formatInline("~~") }
    @objc private func formatCodeAction() { model.formatInline("`") }
    @objc private func formatBulletAction() { model.formatLine(.bullet) }
    @objc private func formatNumberedAction() { model.formatLine(.numbered) }
    @objc private func formatChecklistAction() { model.formatLine(.checkbox) }
}

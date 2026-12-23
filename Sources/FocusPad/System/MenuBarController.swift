import AppKit
import FocusPadKit
import QuartzCore
import ServiceManagement

/// Launch at Login through `SMAppService.mainApp`.
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func toggle() {
        do {
            if isEnabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("FocusPad: Launch at Login could not change state: \(error.localizedDescription)")
        }
    }
}

/// The menu-bar status item: its menu (Show, Start/Pause, Reset, Templates, Task ticker,
/// Launch at Login, Quit) and the optional Task title ticker beside the clock.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    /// Where "Send Feedback…" sends bug reports and feature suggestions.
    static let feedbackURL = URL(string: "https://docs.google.com/forms/d/e/1FAIpQLSc054vt1FGiY7tEfXOvoJ5nCJZ6Lb5Z6VJJcbZR8TXpv5jFzw/viewform?usp=publish-editor")!

    private let model: AppModel
    private let controller: PanelController
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let templatesMenu = NSMenu()
    private let templateItem = NSMenuItem(title: "Start Template", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "Start", action: nil, keyEquivalent: "")
    private let taskItem = NSMenuItem(title: "Show Task in Menu Bar", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: nil, keyEquivalent: "")

    // Ticker state
    /// Display-synced driver (60/120 Hz) so the title glides at the display's refresh rate.
    private var marqueeLink: CADisplayLink?
    private var marqueeLastTimestamp: CFTimeInterval = 0
    /// Horizontal offset in points, advanced by elapsed time (frame-rate independent).
    private var marqueeOffset: CGFloat = 0
    private var marqueeText = ""
    private var textWidthCache: (text: String, width: CGFloat)?
    private var lastRenderedSignature = ""
    private var lastRenderedTitle = ""
    /// True while the status item wears the coral glyph (running, paused or Done).
    private(set) var isGlyphActive = false

    private static let statusFont = NSFont.systemFont(ofSize: 13, weight: .medium)
    private static let timeAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
        .foregroundColor: NSColor.labelColor,
    ]
    private static let marqueeGap: CGFloat = 26
    /// Scroll speed in points per second.
    private static let marqueeSpeed: CGFloat = 24
    /// The timer glyph with the accent palette, configured once.
    private static let tickerIcon: NSImage? = {
        guard let base = NSImage(systemSymbolName: "timer", accessibilityDescription: nil) else { return nil }
        let configuration = NSImage.SymbolConfiguration(paletteColors: [AppKitPalette.accent])
        let icon = base.withSymbolConfiguration(configuration) ?? base
        icon.isTemplate = false
        return icon
    }()

    init(model: AppModel, controller: PanelController) {
        self.model = model
        self.controller = controller
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        if let button = statusItem.button {
            button.image = Self.statusIcon(active: false)
            button.imagePosition = .imageLeading
            button.font = Self.statusFont
            button.toolTip = "FocusPad"
        }
        buildMenu()
        statusItem.menu = menu
        menu.delegate = self
        refresh()
    }

    // MARK: Menu

    private func buildMenu() {
        menu.autoenablesItems = false

        add(to: menu, title: "Show FocusPad  ⌃⌥F", action: #selector(showPanelFromMenu))
        add(to: menu, title: "Sessions…  ⌘P", action: #selector(sessionsFromMenu))
        add(to: menu, title: "Insights…  ⌘H", action: #selector(insightsFromMenu))
        menu.addItem(.separator())

        add(to: menu, item: toggleItem, action: #selector(toggleFromMenu))
        add(to: menu, title: "Reset Session", action: #selector(resetFromMenu))
        menu.addItem(.separator())

        templateItem.submenu = templatesMenu
        templatesMenu.autoenablesItems = false
        menu.addItem(templateItem)
        rebuildTemplates()
        menu.addItem(.separator())

        add(to: menu, item: taskItem, action: #selector(toggleTaskFromMenu))
        add(to: menu, item: loginItem, action: #selector(toggleLoginFromMenu))
        menu.addItem(.separator())

        add(to: menu, title: "Send Feedback…", action: #selector(sendFeedbackFromMenu))
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit FocusPad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    private func add(to menu: NSMenu, title: String, action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
    }

    private func add(to menu: NSMenu, item: NSMenuItem, action: Selector) {
        item.target = self
        item.action = action
        menu.addItem(item)
    }

    func rebuildTemplates() {
        templatesMenu.removeAllItems()
        let templates = model.templates
        if templates.isEmpty {
            let empty = NSMenuItem(title: "No Templates yet", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            templatesMenu.addItem(empty)
        }
        for template in templates {
            let item = NSMenuItem(
                title: "\(template.name) · \(template.durationLabel)",
                action: #selector(startTemplateFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = template.id
            templatesMenu.addItem(item)
        }
        templatesMenu.addItem(.separator())
        let save = NSMenuItem(
            title: "Save Current as Template", action: #selector(saveTemplateFromMenu), keyEquivalent: "")
        save.target = self
        templatesMenu.addItem(save)
    }

    func menuWillOpen(_ menu: NSMenu) {
        rebuildTemplates()
        updateMenuItems()
        updateButton(force: true)
    }

    private func updateMenuItems() {
        toggleItem.title = model.isRunning ? "Pause" : "Start"
        taskItem.state = model.showTaskInMenuBar ? .on : .off
        loginItem.state = LoginItem.isEnabled ? .on : .off
    }

    // MARK: Button

    /// Cheap to call often (five times a second): redraws only when what is shown changed.
    func refresh() {
        updateButton(force: false)
    }

    private func updateButton(force: Bool) {
        guard let button = statusItem.button else { return }
        let state = model.state
        let running = TimerMath.isRunning(state)
        let time = ClockFormat.clock(TimerMath.displayTime(state, now: model.now.timeIntervalSince1970))
        button.toolTip = state.focus.isEmpty ? "FocusPad" : state.focus

        let hasValue = running || state.elapsed > 0 || state.completedAt != nil
        guard hasValue else {
            stopMarquee()
            isGlyphActive = false
            let signature = "idle"
            if force || signature != lastRenderedSignature {
                lastRenderedSignature = signature
                lastRenderedTitle = ""
                button.image = Self.statusIcon(active: false)
                button.imagePosition = .imageLeft
                button.title = ""
            }
            return
        }

        let showTask = model.showTaskInMenuBar && !state.focus.isEmpty
        let title = statusText(state: state, time: time, showTask: showTask)
        let wantsMarquee = showTask && running && !reduceMotion && taskWidth(state.focus) > Layout.tickerViewport

        if wantsMarquee {
            isGlyphActive = true
            if marqueeText != state.focus {
                marqueeText = state.focus
                marqueeOffset = 0
            }
            if lastRenderedSignature != "marquee" {
                lastRenderedSignature = "marquee"
                button.image = marqueeImage(text: state.focus)
                button.imagePosition = .imageLeft
            }
            let clockTitle = "  " + time
            if lastRenderedTitle != clockTitle || force {
                lastRenderedTitle = clockTitle
                button.attributedTitle = NSAttributedString(string: clockTitle, attributes: Self.timeAttributes)
            }
            startMarquee()
        } else {
            stopMarquee()
            marqueeText = ""
            // Running, paused and Done all wear the coral glyph; only the resting idle state is a template.
            let active = running || state.completedAt != nil || state.elapsed > 0
            isGlyphActive = active
            let signature = "static|\(showTask)|\(running)|\(state.completedAt != nil)|\(state.mode)"
            if signature != lastRenderedSignature || force {
                lastRenderedSignature = signature
                button.image = Self.statusIcon(active: active)
                button.imagePosition = .imageLeft
            }
            let fullTitle = "  " + title
            if fullTitle != lastRenderedTitle || force {
                lastRenderedTitle = fullTitle
                button.attributedTitle = NSAttributedString(string: fullTitle, attributes: Self.timeAttributes)
            }
        }
    }

    private func statusText(state: SessionState, time: String, showTask: Bool) -> String {
        guard showTask else { return time }
        let capacity = 18
        if state.focus.count <= capacity { return "\(state.focus)  \(time)" }
        return "\(String(state.focus.prefix(capacity - 1)))…  \(time)"
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private static func statusIcon(active: Bool) -> NSImage? {
        guard let base = NSImage(systemSymbolName: "timer", accessibilityDescription: "FocusPad") else { return nil }
        guard active else {
            base.isTemplate = true
            return base
        }
        let configuration = NSImage.SymbolConfiguration(paletteColors: [AppKitPalette.accent])
        let tinted = base.withSymbolConfiguration(configuration) ?? base
        tinted.isTemplate = false
        return tinted
    }

    // MARK: Task ticker

    private func taskWidth(_ text: String) -> CGFloat {
        if let cache = textWidthCache, cache.text == text { return cache.width }
        let width = (text as NSString).size(withAttributes: [.font: Self.statusFont]).width
        textWidthCache = (text, width)
        return width
    }

    /// Draws the timer glyph plus a clipped slice of the Task title into a backing-scale bitmap
    /// (crisp on Retina, no resolution loss from a 1× image) and advances the slice by elapsed time.
    private func marqueeImage(text: String) -> NSImage? {
        let height: CGFloat = 18
        let iconWidth: CGFloat = 17
        let viewport = Layout.tickerViewport
        let size = NSSize(width: iconWidth + viewport + 2, height: height)
        let scale = statusItem.button?.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let pixelsWide = Int((size.width * scale).rounded())
        let pixelsHigh = Int((size.height * scale).rounded())
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixelsWide, pixelsHigh: pixelsHigh,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: rep)
        else { return nil }
        rep.size = size

        let appearance = statusItem.button?.effectiveAppearance ?? NSApp.effectiveAppearance
        let ns = text as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: Self.statusFont, .foregroundColor: NSColor.labelColor,
        ]
        let textSize = ns.size(withAttributes: attributes)
        let baselineY = (height - textSize.height) / 2
        let offset = marqueeOffset

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        appearance.performAsCurrentDrawingAppearance {
            context.cgContext.clear(CGRect(x: 0, y: 0, width: pixelsWide, height: pixelsHigh))
            Self.tickerIcon?.draw(in: NSRect(x: 1, y: 3, width: 12, height: 12))
            context.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: iconWidth, y: 0, width: viewport, height: height)).addClip()
            let leading = iconWidth - offset
            ns.draw(at: NSPoint(x: leading, y: baselineY), withAttributes: attributes)
            ns.draw(
                at: NSPoint(x: leading + textSize.width + Self.marqueeGap, y: baselineY),
                withAttributes: attributes)
            context.restoreGraphicsState()
        }
        context.flushGraphics()
        NSGraphicsContext.restoreGraphicsState()

        let image = NSImage(size: size)
        image.addRepresentation(rep)
        image.isTemplate = false
        return image
    }

    private func startMarquee() {
        guard marqueeLink == nil, let button = statusItem.button else { return }
        let link = button.displayLink(target: self, selector: #selector(stepMarquee(_:)))
        link.add(to: .main, forMode: .common)
        marqueeLastTimestamp = 0
        marqueeLink = link
    }

    private func stopMarquee() {
        marqueeLink?.invalidate()
        marqueeLink = nil
        marqueeLastTimestamp = 0
    }

    /// One display frame: advance the offset by (elapsed time × speed) and redraw the slice.
    @objc private func stepMarquee(_ link: CADisplayLink) {
        guard let button = statusItem.button, !marqueeText.isEmpty else {
            stopMarquee()
            return
        }
        let timestamp = link.timestamp
        guard marqueeLastTimestamp > 0 else {
            marqueeLastTimestamp = timestamp
            return
        }
        let delta = min(0.05, max(0, timestamp - marqueeLastTimestamp))
        marqueeLastTimestamp = timestamp
        marqueeOffset += CGFloat(delta) * Self.marqueeSpeed
        let loopWidth = taskWidth(marqueeText) + Self.marqueeGap
        if loopWidth > 0, marqueeOffset >= loopWidth {
            marqueeOffset = marqueeOffset.truncatingRemainder(dividingBy: loopWidth)
        }
        if let image = marqueeImage(text: marqueeText) {
            button.image = image
        }
    }

    // MARK: Test hooks (self-test on an isolated store)

    /// Titles of the menu-bar items, in order, without separators.
    var menuItemTitles: [String] {
        menu.items.filter { !$0.isSeparatorItem }.map(\.title)
    }

    /// The "Send Feedback…" menu item.
    var feedbackMenuItem: NSMenuItem? {
        menu.items.first { $0.title == "Send Feedback…" }
    }

    /// True while the display link is driving the ticker.
    var isTickerRunning: Bool { marqueeLink != nil }
    var tickerText: String { marqueeText }
    var tickerOffset: CGFloat { marqueeOffset }

    /// Renders one ticker frame at a given scroll offset, without changing the live ticker.
    func tickerFrame(offset: CGFloat) -> NSImage? {
        let savedOffset = marqueeOffset
        marqueeOffset = offset
        defer { marqueeOffset = savedOffset }
        return marqueeImage(text: model.state.focus)
    }

    /// Advances the slice by one simulated display frame of `delta` seconds (for the self-test).
    func advanceTicker(by delta: CFTimeInterval) {
        guard let button = statusItem.button, !marqueeText.isEmpty else { return }
        marqueeOffset += CGFloat(delta) * Self.marqueeSpeed
        let loopWidth = taskWidth(marqueeText) + Self.marqueeGap
        if loopWidth > 0, marqueeOffset >= loopWidth {
            marqueeOffset = marqueeOffset.truncatingRemainder(dividingBy: loopWidth)
        }
        if let image = marqueeImage(text: marqueeText) { button.image = image }
    }

    // MARK: Menu actions

    @objc private func showPanelFromMenu() {
        controller.showPanel()
    }

    @objc private func sessionsFromMenu() {
        controller.handleDrawerRequest(.sessions)
    }

    @objc private func insightsFromMenu() {
        controller.handleDrawerRequest(.insights)
    }

    @objc private func toggleFromMenu() {
        model.toggleTimer()
        updateMenuItems()
    }

    @objc private func resetFromMenu() {
        model.resetSession()
        updateMenuItems()
    }

    @objc private func toggleTaskFromMenu() {
        model.setShowTaskInMenuBar(!model.showTaskInMenuBar)
        updateMenuItems()
        updateButton(force: true)
    }

    @objc private func toggleLoginFromMenu() {
        LoginItem.toggle()
        updateMenuItems()
    }

    @objc private func sendFeedbackFromMenu() {
        NSWorkspace.shared.open(Self.feedbackURL)
    }

    @objc private func saveTemplateFromMenu() {
        model.saveCurrentAsTemplate()
        rebuildTemplates()
    }

    @objc private func startTemplateFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let template = model.templates.first(where: { $0.id == id })
        else { return }
        model.startTemplate(template)
        updateMenuItems()
    }
}

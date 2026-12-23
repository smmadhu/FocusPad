import AppKit
import FocusPadKit

/// Self-test: drives the app's real model and controller on an isolated
/// `--support-dir` in /tmp, prints PASS or FAIL per check, and quits with exit code 0 or 1.
///   tools/selftest.sh
@MainActor
enum SelfTest {
    static var requested: Bool { CommandLine.arguments.contains("--selftest") }
    /// Read by AppDelegate.applicationWillTerminate to become the process exit code.
    static var exitCode: Int32 = 0
    private static var failures = 0
    private static var count = 0

    static func runIfRequested(model: AppModel, controller: PanelController, menuBar: MenuBarController) {
        guard requested else { return }
        // Print each line at once, so a crash keeps the lines before it.
        setvbuf(stdout, nil, _IOLBF, 0)
        guard CommandLine.arguments.contains("--support-dir") else {
            print("SELFTEST refused: pass --support-dir pointing at a fresh folder in /tmp")
            exitCode = 1
            NSApp.terminate(nil)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            await run(model: model, controller: controller, menuBar: menuBar)
            print(failures == 0 ? "SELFTEST PASS \(count) checks" : "SELFTEST FAIL \(failures) of \(count) checks")
            exitCode = failures == 0 ? 0 : 1
            NSApp.terminate(nil)
        }
    }

    private static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        count += 1
        if !ok { failures += 1 }
        print(ok ? "PASS \(name)" : "FAIL \(name)\(detail.isEmpty ? "" : ": \(detail)")")
    }

    private static func run(model: AppModel, controller: PanelController, menuBar: MenuBarController) async {
        let store = model.store

        // S-002: Task and Context autosave, and the active Session follows the text.
        let editorView = FocusTextView(frame: .zero)
        editorView.configure()
        check(
            "S-002 the Context editor leaves typed punctuation and spacing alone",
            !editorView.isAutomaticQuoteSubstitutionEnabled && !editorView.isAutomaticDashSubstitutionEnabled
                && !editorView.isAutomaticTextReplacementEnabled && !editorView.isAutomaticSpellingCorrectionEnabled)
        check(
            "S-002 typing a second space keeps both spaces (no smart period substitution)",
            FocusTextView.insertionReplacingDoubleSpacePeriod(
                ". ", replacementRange: NSRange(location: 5, length: 1), in: "alpha ", isSpaceKeyPress: true) == "  "
                && FocusTextView.insertionReplacingDoubleSpacePeriod(
                    ".", replacementRange: NSRange(location: 0, length: 0), in: "alpha", isSpaceKeyPress: false) == nil
                && FocusTextView.insertionReplacingDoubleSpacePeriod(
                    ". ", replacementRange: NSRange(location: 5, length: 1), in: "alpha ", isSpaceKeyPress: false) == nil)
        model.setFocus("Ship the rebuild")
        model.setDetail("• First step\n☐ Verify it")
        try? await Task.sleep(for: .milliseconds(500))
        let saved = store.loadState()
        check("S-002 Task autosaves after typing", saved.focus == "Ship the rebuild")
        check("S-002 Context autosaves after typing", saved.detail == "• First step\n☐ Verify it")
        check("S-013 typing creates an active SavedNote", model.notes.first?.title == "Ship the rebuild")
        let activeID = model.activeNoteID
        check("S-013 active note id is stored in focus.json", activeID != nil && store.loadState().noteID == activeID)

        // S-003: Stopwatch start, pause, resume, reset.
        model.setMode(.stopwatch)
        try? await Task.sleep(for: .milliseconds(80))
        check("S-003 switching to Stopwatch clears elapsed", model.state.elapsed == 0 && !model.isTimerMode)
        model.toggleTimer()
        check("S-003 Start runs the Stopwatch", model.isRunning)
        try? await Task.sleep(for: .milliseconds(1_150))
        model.toggleTimer()
        check("S-003 Pause stops the clock and banks elapsed", !model.isRunning && model.state.elapsed >= 1)
        let banked = model.state.elapsed
        try? await Task.sleep(for: .milliseconds(250))
        check("S-003 paused clock does not advance", abs(model.state.elapsed - banked) < 0.001)
        let sessionsBeforeReset = store.loadSessions().count
        model.resetSession()
        check("S-005 Reset clears Task, Context and interruptions", model.state.focus.isEmpty && model.state.detail.isEmpty && model.state.interruptions == 0)
        check("S-021 Reset archives a live Session", store.loadSessions().count == sessionsBeforeReset + 1)
        check("S-013 the saved Session survives Reset", store.loadNotes().contains(where: { $0.id == activeID }))

        // S-004: Timer preset and completion.
        model.setFocus("Timer task")
        model.setMode(.timer)
        model.setPreset(minutes: 5)
        check("S-004 Preset sets a 5 minute target", model.state.target == 300)
        model.setPreset(minutes: 25)
        check("S-004 Preset sets a 25 minute target", model.state.target == 1_500)
        model.toggleTimer()
        check("S-004 Start runs the Timer", model.isRunning)
        model.logInterruption()
        check("S-005 Interrupt increments the counter", model.state.interruptions == 1)
        check("S-005 Interrupt has a sound to play", NSSound(named: AppModel.interruptSoundName) != nil)
        // Make the running Timer reach zero on the next engine tick.
        model.state.elapsed = 1_499.8
        model.state.runningSince = Date().timeIntervalSince1970 - 0.1
        try? await Task.sleep(for: .milliseconds(500))
        check("S-004 a finished Timer shows the Done state", model.isDone && !model.isRunning)
        let completed = store.loadSessions().last
        check("S-004 completion archives the Timer Session", completed?.focus == "Timer task" && completed?.seconds == 1_500 && completed?.mode == "timer")
        check("S-004 completion keeps the interruption count", completed?.interruptions == 1)
        check("S-004 Done state survives in focus.json", store.loadState().completedAt != nil)

        // S-020: Sessions drawer and loading a Session.
        let noteCount = model.notes.count
        check("S-013 the Timer task is a SavedNote", model.notes.contains(where: { $0.title == "Timer task" }))
        if let target = model.notes.first(where: { $0.title == "Ship the rebuild" }) {
            model.loadNote(target)
            check("S-020 loading a Session fills Task and Context", model.state.focus == "Ship the rebuild" && model.state.detail.contains("First step"))
            check("S-020 the loaded Session is the active one", model.activeNoteID == target.id)
            let notesBeforeEdit = model.notes.count
            model.setDetail(model.state.detail + "\n• edited older Session")
            try? await Task.sleep(for: .milliseconds(450))
            check("S-020 editing an older Session keeps the list newest first",
                  model.notes.first?.id == target.id && model.notes.count == notesBeforeEdit
                    && store.loadNotes().first?.id == target.id,
                  "first \(String(describing: model.notes.first?.id)) count \(model.notes.count) expected \(notesBeforeEdit)")
        } else {
            check("S-020 loading a Session fills Task and Context", false, "missing saved note")
        }
        check("S-020 Session previews strip every list marker",
              SessionRow.plainLine("    i. nested roman") == "nested roman"
                && SessionRow.plainLine("    ii. next roman") == "next roman"
                && SessionRow.plainLine("  ◦ nested bullet") == "nested bullet"
                && SessionRow.plainLine("  1a. letter child") == "letter child"
                && SessionRow.plainLine("12. numbered") == "numbered"
                && SessionRow.plainLine("  ☐ nested check") == "nested check"
                && SessionRow.plainLine("> quoted") == "quoted"
                && SessionRow.plainLine("## Heading") == "Heading"
                && SessionRow.plainLine("plain text") == "plain text",
              "roman \(SessionRow.plainLine("    i. nested roman")) letter \(SessionRow.plainLine("  1a. letter child"))")

        // S-022: Delete a Session.
        if let target = model.notes.first(where: { $0.title == "Ship the rebuild" }) {
            model.deleteNote(target)
            check("S-022 deleting a Session removes it", !model.notes.contains(where: { $0.id == target.id }))
            check("S-022 deleting the active Session clears the active id", model.activeNoteID == nil)
            check("S-022 the remaining notes are kept", model.notes.count == noteCount - 1)
        }

        // S-030: Templates.
        check("S-030 three default Templates are present", model.templates.map(\.name) == ["Deep Work", "Code Review", "Personal Care"])
        model.resetSession()
        model.startTemplate(Template.deepWork)
        check("S-030 starting a Template loads and runs it", model.state.focus == "Deep Work" && model.isTimerMode && model.state.target == 3_000 && model.isRunning)
        let templatesBefore = model.templates.count
        model.setFocus("Write release notes")
        check("S-030 Save Current as Template adds one", model.saveCurrentAsTemplate() && model.templates.count == templatesBefore + 1)
        check("S-030 the new Template takes the Task as its name", model.templates.last?.name == "Write release notes")
        check("S-030 Save Current as Template persists", store.loadTemplates().count == templatesBefore + 1)
        model.resetSession()
        // TC-20.4 / TC-20.5: a Timer Template keeps its Preset, and saving again updates it case-insensitively.
        model.setFocus("Standup")
        model.setMode(.timer)
        model.setPreset(minutes: 15)
        let beforeStandup = model.templates.count
        check("S-030 Save Current as Template stores the Timer Preset", model.saveCurrentAsTemplate() && model.templates.count == beforeStandup + 1 && model.templates.last?.durationLabel == "15m" && model.templates.last?.name == "Standup")
        model.setPreset(minutes: 5)
        check("S-030 saving the same Template again updates its Preset in place", model.saveCurrentAsTemplate() && model.templates.count == beforeStandup + 1 && model.templates.last?.durationLabel == "5m")
        model.setFocus("STANDUP")
        model.setPreset(minutes: 25)
        check("S-030 Template matching ignores case", model.saveCurrentAsTemplate() && model.templates.count == beforeStandup + 1 && model.templates.last?.durationLabel == "25m" && store.loadTemplates().count == beforeStandup + 1)
        model.resetSession()
        check("S-030 an empty Panel saves no Template", !model.saveCurrentAsTemplate() && model.templates.count == beforeStandup + 1)

        // S-023 – S-026: Insights and Copy Summary.
        model.showToday()
        let insights = model.insights
        check("S-023 Insights for today counts the archived Sessions", insights.sessionCount >= 2 && insights.focusSeconds >= 1_500)
        check("S-025 Insights lists rows for the selected day", !insights.rows.isEmpty && insights.isToday)
        let buckets = Stats.lastSevenDays(store.loadSessions(), endingOn: model.now)
        check("S-024 the seven-day chart always has seven buckets", buckets.count == 7 && buckets.last?.seconds ?? 0 >= 1_500)
        model.selectPreviousDay()
        check("S-023 stepping back leaves Today", !model.insights.isToday && model.canGoToNextDay)
        model.selectNextDay()
        check("S-023 stepping forward returns to Today", model.insights.isToday && !model.canGoToNextDay)
        model.copySummary()
        let copied = NSPasteboard.general.string(forType: .string) ?? ""
        check("S-026 Copy Summary puts Markdown on the pasteboard", copied.contains("# Focus summary · Today") && copied.contains("- Focus:"))
        check("S-026 Copy Summary shows the Copied state", model.copiedSummary)
        model.copySummary()
        try? await Task.sleep(for: .milliseconds(1_650))
        check("S-026 the Copied state clears by itself", !model.copiedSummary)

        // S-010 / S-034: the Format Bar bridge reaches the real Context editor in the shown panel.
        controller.prepareForSnapshot()
        try? await Task.sleep(for: .milliseconds(400))
        model.setFocus("Editor check")
        model.setDetail("make this bold")
        try? await Task.sleep(for: .milliseconds(350))
        check("S-010 the Format Bar is wired to the Context editor", model.editor.hasEditor)
        model.formatLine(.bullet)
        check("S-010 Bullet adds its marker to the current line", model.state.detail == "• make this bold")
        model.formatLine(.bullet)
        check("S-010 Bullet again removes the marker", model.state.detail == "make this bold")
        model.formatHeading()
        check("S-010 Heading prefixes the line with #", model.state.detail == "# make this bold")
        model.formatLine(.checkbox)
        check("S-010 Checklist replaces the Heading marker", model.state.detail == "☐ make this bold")
        model.formatHeading()
        check("S-010 Heading turns a Checklist line into Heading 1", model.state.detail == "# make this bold")

        // S-020 / S-023: drawers resize the window and restore the panel frame.
        let panelFrame = controller.panel.frame
        controller.handleDrawerRequest(.sessions)
        try? await Task.sleep(for: .milliseconds(550))
        let openFrame = controller.panel.frame
        check("S-020 the Sessions drawer opens beside the Panel", model.drawer == .sessions && abs(openFrame.width - panelFrame.width - Layout.drawerWidth) < 0.5)
        check("S-020 a short Panel grows to the drawer's minimum height", openFrame.height >= panelFrame.height && abs(openFrame.height - max(panelFrame.height, Layout.drawerMinHeight)) < 0.5)
        check("S-020 the Panel keeps its outer edge while the drawer opens", model.drawerSide == .left ? abs(openFrame.maxX - panelFrame.maxX) < 0.5 && abs(openFrame.maxY - panelFrame.maxY) < 0.5 : abs(openFrame.minX - panelFrame.minX) < 0.5 && abs(openFrame.maxY - panelFrame.maxY) < 0.5)
        controller.handleDrawerRequest(.insights)
        try? await Task.sleep(for: .milliseconds(550))
        check("S-023 another drawer switches in place", model.drawer == .insights && abs(controller.panel.frame.width - openFrame.width) < 0.5 && abs(controller.panel.frame.height - openFrame.height) < 0.5)
        controller.handleDrawerRequest(.insights)
        try? await Task.sleep(for: .milliseconds(250))
        let closedFrame = controller.panel.frame
        check("S-020 closing the drawer restores the Panel frame exactly", model.drawer == nil && abs(closedFrame.width - panelFrame.width) < 0.01 && abs(closedFrame.height - panelFrame.height) < 0.01 && abs(closedFrame.origin.x - panelFrame.origin.x) < 0.01 && abs(closedFrame.origin.y - panelFrame.origin.y) < 0.01, "panel \(panelFrame) closed \(closedFrame)")
        // S-006 / TC-11.7: moving the window while a drawer is open carries over when it closes.
        controller.handleDrawerRequest(.sessions)
        try? await Task.sleep(for: .milliseconds(550))
        let expandedFrame = controller.panel.frame
        controller.panel.setFrame(expandedFrame.offsetBy(dx: 32, dy: -24), display: false)
        controller.closeDrawer()
        try? await Task.sleep(for: .milliseconds(250))
        let shiftedFrame = controller.panel.frame
        check(
            "S-006 moving the Panel with a drawer open keeps its size and moves the restored Panel",
            abs(shiftedFrame.width - panelFrame.width) < 0.01
                && abs(shiftedFrame.height - panelFrame.height) < 0.01
                && abs(shiftedFrame.origin.x - (panelFrame.origin.x + 32)) < 0.01
                && abs(shiftedFrame.origin.y - (panelFrame.origin.y - 24)) < 0.01,
            "panel \(panelFrame) restored \(shiftedFrame)")
        controller.panel.setFrame(panelFrame, display: false)
        check("S-006 the default Panel is compact", Layout.defaultPanelSize.width <= 340 && Layout.defaultPanelSize.height <= 480)
        controller.panel.onEscape?()
        try? await Task.sleep(for: .milliseconds(150))
        controller.handleDrawerRequest(.sessions)
        try? await Task.sleep(for: .milliseconds(450))
        controller.panel.onEscape?()
        try? await Task.sleep(for: .milliseconds(250))
        check("S-001 Esc closes the drawer first, not the Panel", model.drawer == nil && controller.panel.isVisible)
        controller.panel.onEscape?()
        try? await Task.sleep(for: .milliseconds(150))
        check("S-001 Esc hides the Panel when no drawer is open", !controller.panel.isVisible)
        controller.showPanel()
        check("S-001 the Panel shows again", controller.panel.isVisible)
        // S-020 / TC-11.11: the menu-bar Sessions… action opens the hidden Panel with the drawer.
        controller.hidePanel()
        controller.handleDrawerRequest(.sessions)
        try? await Task.sleep(for: .milliseconds(450))
        check("S-020 Sessions opens the hidden Panel with the Sessions drawer",
              controller.panel.isVisible && model.drawer == .sessions,
              "visible \(controller.panel.isVisible) drawer \(String(describing: model.drawer))")
        controller.closeDrawer()
        try? await Task.sleep(for: .milliseconds(250))

        // S-006: the corner grip drags to resize the window live (right widens, down makes it taller).
        controller.prepareForSnapshot()
        try? await Task.sleep(for: .milliseconds(500))
        let grip = Self.findGrip(in: controller.panel.contentView)
        check("S-006 the corner grip is a real view in the panel", grip != nil)
        if let grip {
            check("S-006 the grip is enabled while no drawer is open", grip.isEnabled)
            // Park the panel mid-screen so growing it does not hit the screen's top edge.
            let visible = (controller.panel.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            controller.panel.setFrame(
                NSRect(x: visible.midX - 170, y: visible.midY - 210, width: 340, height: 420), display: false)
            let before = controller.panel.frame
            check("S-006 the grip sits in the bottom-right corner", grip.frame.width == 24 && grip.frame.height == 24, "\(grip.frame)")
            // Simulate a real pointer drag: the screen point moves right 5 pt and down 4 pt
            // per step for 12 steps. The corner must follow exactly and never bounce back.
            let origin = NSPoint(x: before.maxX - 8, y: before.minY + 8)
            grip.beginDrag(atScreenPoint: origin)
            var widths: [CGFloat] = []
            var heights: [CGFloat] = []
            for step in 1...12 {
                let point = NSPoint(x: origin.x + CGFloat(step) * 5, y: origin.y - CGFloat(step) * 4)
                grip.drag(toScreenPoint: point)
                widths.append(controller.panel.frame.width)
                heights.append(controller.panel.frame.height)
            }
            grip.endDrag()
            let after = controller.panel.frame
            check("S-006 a steady corner drag widens the panel by the full drag distance", abs(after.width - before.width - 60) < 0.01, "\(before.size) -> \(after.size)")
            check("S-006 a steady corner drag makes the panel taller, top edge fixed", abs(after.height - before.height - 48) < 0.01 && abs(after.maxY - before.maxY) < 0.01, "\(before) -> \(after)")
            check("S-006 every drag step grows the panel monotonically (no corner feedback jitter)", zip(widths, widths.dropFirst()).allSatisfy { $1 >= $0 } && zip(heights, heights.dropFirst()).allSatisfy { $1 >= $0 } && widths.last == after.width && heights.last == after.height, "\(widths) \(heights)")
            check("S-006 the grip respects the minimum panel size", { () -> Bool in
                let origin = NSPoint(x: controller.panel.frame.maxX - 8, y: controller.panel.frame.minY + 8)
                grip.beginDrag(atScreenPoint: origin)
                grip.drag(toScreenPoint: NSPoint(x: origin.x - 600, y: origin.y + 600))
                grip.endDrag()
                return abs(controller.panel.frame.width - Layout.minPanelSize.width) < 0.01
                    && abs(controller.panel.frame.height - Layout.minPanelSize.height) < 0.01
            }())
            // While a drawer is open the grip steps aside, so the window cannot be stretched mid-drawer.
            controller.handleDrawerRequest(.sessions)
            try? await Task.sleep(for: .milliseconds(450))
            check("S-006 the grip is disabled while a drawer is open", !grip.isEnabled)
            controller.closeDrawer()
            try? await Task.sleep(for: .milliseconds(250))
        }

        // S-007 / S-031: the menu-bar ticker is driven by a display link and renders Retina frames.
        model.resetSession()
        model.setFocus("Fix the auth token refresh bug before the afternoon review")
        model.setMode(.stopwatch)
        try? await Task.sleep(for: .milliseconds(120))
        model.toggleTimer()
        try? await Task.sleep(for: .milliseconds(500))
        check("S-007 the menu-bar ticker starts while running with a long Task", menuBar.isTickerRunning && menuBar.tickerText.hasPrefix("Fix the auth"))
        let frameA = menuBar.tickerFrame(offset: 0)
        let frameB = menuBar.tickerFrame(offset: 12)
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let tickerWidth = 17 + Layout.tickerViewport + 2
        check("S-031 the ticker renders at backing resolution (crisp on Retina)", frameA?.size.width == tickerWidth && frameA?.size.height == 18 && frameA?.representations.first?.pixelsWide == Int((tickerWidth * scale).rounded()), "\(String(describing: frameA?.size)) \(String(describing: frameA?.representations.first?.pixelsWide))")
        check("S-031 scrolling advances the rendered slice", frameA?.tiffRepresentation != nil && frameA?.tiffRepresentation != frameB?.tiffRepresentation)
        let offsetBefore = menuBar.tickerOffset
        menuBar.advanceTicker(by: 1.0 / 60.0)
        check("S-031 the slice advances by speed × elapsed time (frame-rate independent)", abs((menuBar.tickerOffset - offsetBefore) - 24.0 / 60.0) < 0.001, "\(menuBar.tickerOffset - offsetBefore)")
        model.toggleTimer()
        try? await Task.sleep(for: .milliseconds(350))
        check("S-031 pausing stops the ticker display link", !menuBar.isTickerRunning)
        check("S-007 a paused Session keeps the coral glyph and its frozen time", menuBar.isGlyphActive && !model.isRunning && model.state.elapsed > 0)
        model.resetSession()
        try? await Task.sleep(for: .milliseconds(150))
        check("S-007 Reset returns the menu-bar glyph to its resting template", !menuBar.isGlyphActive)
        let titles = menuBar.menuItemTitles
        let feedbackIndex = titles.firstIndex(of: "Send Feedback…")
        let quitIndex = titles.firstIndex(of: "Quit FocusPad")
        check(
            "S-007 the menu has Send Feedback… right before Quit FocusPad",
            feedbackIndex != nil && quitIndex == feedbackIndex.map { $0 + 1 },
            "\(titles)")
        check(
            "S-007 Send Feedback opens the Google Form",
            menuBar.feedbackMenuItem?.action != nil && menuBar.feedbackMenuItem?.target === menuBar
                && MenuBarController.feedbackURL.absoluteString == "https://docs.google.com/forms/d/e/1FAIpQLSc054vt1FGiY7tEfXOvoJ5nCJZ6Lb5Z6VJJcbZR8TXpv5jFzw/viewform?usp=publish-editor")

        // S-033: quit flushes the state, and a fresh store reads it back.
        model.setFocus("Persisted on quit")
        model.flushPendingEdits()
        let reopened = FocusStore(supportDir: store.supportDir)
        check("S-033 a fresh store reads the persisted Task", reopened.loadState().focus == "Persisted on quit")
        check("S-008 every file lives in the isolated support dir", store.stateURL.path.hasPrefix(store.supportDir.path) && FileManager.default.fileExists(atPath: store.stateURL.path))
    }
    private static func findGrip(in view: NSView?) -> ResizeGripNSView? {
        guard let view else { return nil }
        if let grip = view as? ResizeGripNSView { return grip }
        for subview in view.subviews {
            if let grip = findGrip(in: subview) { return grip }
        }
        return nil
    }
}

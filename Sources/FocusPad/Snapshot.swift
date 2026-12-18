import AppKit
import FocusPadKit

/// Screenshot mode for visual review.
///   APP_SNAPSHOT=/tmp/FocusPad-shots FocusPad --support-dir /tmp/FocusPad-test-store
/// writes `<state>-light.png` and `<state>-dark.png` for every state below, plus a
/// `<state>-<mode>-layout.json` with the grid probes (tools/check-layout.swift), then quits.
/// `APP_SNAPSHOT_STATES=panel-timer,sessions` limits which states are captured.
@MainActor
enum Snapshot {
    static var requested: Bool {
        guard let dir = ProcessInfo.processInfo.environment["APP_SNAPSHOT"] else { return false }
        return !dir.isEmpty
    }

    static func runIfRequested(model: AppModel, controller: PanelController) {
        guard let dir = ProcessInfo.processInfo.environment["APP_SNAPSHOT"], !dir.isEmpty else { return }
        guard CommandLine.arguments.contains("--support-dir") else {
            print("SNAPSHOT refused: pass --support-dir pointing at a fresh folder in /tmp")
            NSApp.terminate(nil)
            return
        }
        Task { @MainActor in
            await run(outputDir: dir, model: model, controller: controller)
            print("SNAPSHOT done \(dir)")
            NSApp.terminate(nil)
        }
    }

    // MARK: Run

    private struct Scenario {
        let name: String
        let state: SessionState
        let notes: [SavedNote]
        let sessions: [SessionRecord]
        let drawer: AppModel.Drawer?
        let formatBar: Bool
    }

    private static func run(outputDir dir: String, model: AppModel, controller: PanelController) async {
        let env = ProcessInfo.processInfo.environment
        let only = env["APP_SNAPSHOT_STATES"].map { Set($0.split(separator: ",").map(String.init)) }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? await Task.sleep(for: .milliseconds(900))
        controller.prepareForSnapshot()
        try? await Task.sleep(for: .milliseconds(450))

        for mode in ["light", "dark"] {
            NSApp.appearance = NSAppearance(named: mode == "light" ? .aqua : .darkAqua)
            // Fresh state per mode so running clocks stay at the intended times.
            let scenarios = makeScenarios(now: Date())
            for scenario in scenarios where only?.contains(scenario.name) ?? true {
                controller.prepareForSnapshot()
                try? await Task.sleep(for: .milliseconds(120))
                model.loadForTesting(state: scenario.state, notes: scenario.notes, sessions: scenario.sessions)
                model.isFormatBarVisible = scenario.formatBar
                model.copiedSummary = false
                try? await Task.sleep(for: .milliseconds(260))
                if let drawer = scenario.drawer {
                    controller.handleDrawerRequest(drawer)
                }
                try? await Task.sleep(for: .milliseconds(900))
                capture(to: "\(dir)/\(scenario.name)-\(mode).png", window: controller.panel)
            }
        }
    }

    /// Captures the real window with `screencapture -l`, so shadows, corners, and text look
    /// exactly as on screen. Falls back to drawing the view hierarchy without Screen Recording.
    private static func capture(to path: String, window: NSWindow) {
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
        let size = window.contentView?.bounds.size ?? .zero
        GridProbes.shared.write(to: path.replacingOccurrences(of: ".png", with: "-layout.json"), window: size)
        try? FileManager.default.removeItem(atPath: path)
        for _ in 1...3 {
            let shot = Process()
            shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            shot.arguments = ["-x", "-o", "-l", String(window.windowNumber), path]
            try? shot.run()
            shot.waitUntilExit()
            if FileManager.default.fileExists(atPath: path) {
                print("SNAPSHOT \(path)")
                return
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        guard let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
            print("SNAPSHOT \(path) (fallback: no Screen Recording permission)")
        }
    }

    // MARK: Fixtures

    /// A paused sample state at a chosen elapsed time (used by the README demo recording).
    static func demoFixture(pausedAt elapsed: Double) -> (state: SessionState, notes: [SavedNote], sessions: [SessionRecord]) {
        let now = Date()
        let sessions = sampleSessions(now: now, calendar: Calendar.current)
        let notes = sampleNotes(now: now)
        let state = SessionState(
            focus: "Fix the auth token refresh bug", detail: notes[0].detail, mode: "timer",
            target: 1_500, elapsed: elapsed, runningSince: nil, completedAt: nil,
            interruptions: 0, noteID: notes[0].id, updatedAt: now.timeIntervalSince1970)
        return (state, notes, sessions)
    }

    private static func makeScenarios(now: Date) -> [Scenario] {
        let calendar = Calendar.current
        let sessions = sampleSessions(now: now, calendar: calendar)
        let notes = sampleNotes(now: now)
        let timestamp = now.timeIntervalSince1970

        let timerState = SessionState(
            focus: "Fix the auth token refresh bug", detail: notes[0].detail, mode: "timer",
            target: 1_500, elapsed: 0, runningSince: timestamp - (1_500 - 587), completedAt: nil,
            interruptions: 0, noteID: notes[0].id, updatedAt: timestamp)
        let stopwatchState = SessionState(
            focus: "Refactor the auth flow", detail: notes[1].detail, mode: "stopwatch",
            target: 1_500, elapsed: 0, runningSince: timestamp - 4_254, completedAt: nil,
            interruptions: 0, noteID: notes[1].id, updatedAt: timestamp)
        let pausedState = SessionState(
            focus: "Code review: payment retries", detail: notes[2].detail, mode: "timer",
            target: 1_500, elapsed: 750, runningSince: nil, completedAt: nil,
            interruptions: 2, noteID: notes[2].id, updatedAt: timestamp)
        let doneState = SessionState(
            focus: "Write weekly update", detail: notes[3].detail, mode: "timer",
            target: 1_500, elapsed: 1_500, runningSince: nil, completedAt: timestamp - 120,
            interruptions: 0, noteID: notes[3].id, updatedAt: timestamp)
        let formatState = SessionState(
            focus: "Deep work: API pagination",
            detail: """
            # Weekly review
            1. Ship `refresh_token` retry.
              1a. Check the slow path and make sure a wrapped line lines up under the text.
              1b. Add a regression test.
            ☑ Verify after a long idle.
            """,
            mode: "timer", target: 1_500, elapsed: 0, runningSince: nil, completedAt: nil,
            interruptions: 0, noteID: notes[4].id, updatedAt: timestamp)
        let insightsState = SessionState(
            focus: "Fix the auth token refresh bug", detail: notes[0].detail, mode: "timer",
            target: 1_500, elapsed: 0, runningSince: timestamp - (18 * 60 + 6), completedAt: nil,
            interruptions: 0, noteID: notes[0].id, updatedAt: timestamp)
        let emptyState = SessionState()

        return [
            Scenario(name: "panel-timer", state: timerState, notes: notes, sessions: sessions, drawer: nil, formatBar: false),
            Scenario(name: "panel-stopwatch", state: stopwatchState, notes: notes, sessions: sessions, drawer: nil, formatBar: false),
            Scenario(name: "panel-paused", state: pausedState, notes: notes, sessions: sessions, drawer: nil, formatBar: false),
            Scenario(name: "panel-done", state: doneState, notes: notes, sessions: sessions, drawer: nil, formatBar: false),
            Scenario(name: "format-bar", state: formatState, notes: notes, sessions: sessions, drawer: nil, formatBar: true),
            Scenario(name: "panel-empty", state: emptyState, notes: [], sessions: [], drawer: nil, formatBar: false),
            Scenario(name: "sessions", state: timerState, notes: notes, sessions: sessions, drawer: .sessions, formatBar: false),
            Scenario(name: "sessions-empty", state: emptyState, notes: [], sessions: [], drawer: .sessions, formatBar: false),
            Scenario(name: "insights", state: insightsState, notes: notes, sessions: sessions, drawer: .insights, formatBar: false),
        ]
    }

    /// Six earlier days giving 60, 90, 45, 75, 65 and 105 minutes, plus 65 finished minutes today.
    private static func sampleSessions(now: Date, calendar: Calendar) -> [SessionRecord] {
        let today = calendar.startOfDay(for: now)
        func moment(_ daysBack: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: -daysBack, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        func record(_ title: String, minutes: Double, ended: Date, mode: String = "timer",
                    interruptions: Int = 0) -> SessionRecord {
            SessionRecord(
                focus: title, detail: "", seconds: minutes * 60, mode: mode,
                target: mode == "timer" ? minutes * 60 : nil, interruptions: interruptions, endedAt: ended)
        }
        return [
            record("Weekly planning", minutes: 60, ended: moment(6, 10)),
            record("Deep work: parser rewrite", minutes: 60, ended: moment(5, 10)),
            record("Code review: queue fixes", minutes: 30, ended: moment(5, 14)),
            record("Write weekly update", minutes: 45, ended: moment(4, 11)),
            record("Deep work: API pagination", minutes: 50, ended: moment(3, 10)),
            record("Fix flaky login test", minutes: 25, ended: moment(3, 15)),
            record("Refactor the auth flow", minutes: 40, ended: moment(2, 10)),
            record("Code review: payment retries", minutes: 25, ended: moment(2, 14)),
            record("Deep work: search ranking", minutes: 50, ended: moment(1, 9)),
            record("Write design doc", minutes: 30, ended: moment(1, 12)),
            record("Fix flaky login test", minutes: 25, ended: moment(1, 15)),
            record("Fix flaky login test", minutes: 25, ended: moment(0, 9, 20), interruptions: 1),
            record("Deep work: API pagination", minutes: 40, ended: moment(0, 11, 0)),
        ]
    }

    private static func sampleNotes(now: Date) -> [SavedNote] {
        let timestamp = now.timeIntervalSince1970
        return [
            SavedNote(
                id: "note-auth-bug", title: "Fix the auth token refresh bug",
                detail: "• Repro: expired token after sleep.\n  ◦ Check the refresh race in the client.\n• Cold start still fails.\n☑ Reproduced on a cold start.\n☐ Verify after a long idle.",
                savedAt: timestamp - 20),
            SavedNote(
                id: "note-auth-flow", title: "Refactor the auth flow",
                detail: "One task. One screen.\nRemaining: wire token flow.",
                savedAt: timestamp - 6 * 60),
            SavedNote(
                id: "note-review", title: "Code review: payment retries",
                detail: "• Read the diff end to end.\n☐ Leave one actionable comment.",
                savedAt: timestamp - 2 * 3_600),
            SavedNote(
                id: "note-weekly", title: "Write weekly update",
                detail: "• Shipped auth refresh.\n• Next: API pagination.",
                savedAt: timestamp - 26 * 3_600),
            SavedNote(
                id: "note-pagination", title: "Deep work: API pagination",
                detail: "• Cursor rules\n1. First test\n2. Then handler\n☐ Verify the slow path",
                savedAt: timestamp - 29 * 3_600),
            SavedNote(
                id: "note-flaky", title: "Fix flaky login test",
                detail: "• Repro on CI with a slow network.\n☐ Remove the sleep in the helper.",
                savedAt: timestamp - 2 * 86_400),
        ]
    }
}

import AppKit
import FocusPadKit
import Observation
import SwiftUI

/// Connects the format bar and menu commands to whichever Context editor is on screen.
@MainActor
final class EditorBridge {
    var toggleLine: ((LinePrefix) -> Void)?
    var cycleHeading: (() -> Void)?
    var toggleInline: ((String) -> Void)?

    var hasEditor: Bool { toggleLine != nil }
}

/// App-wide state. Views read it from the environment; the menu bar and hotkey call its actions.
@Observable
@MainActor
final class AppModel {
    enum Drawer: String, Equatable, Sendable {
        case sessions, insights
    }

    enum DrawerSide: Equatable, Sendable {
        case left, right
    }

    // MARK: Observed state

    var state: SessionState
    /// Advances five times a second; only clock-aware views read it.
    var now: Date = Date()
    var notes: [SavedNote] = []
    var templates: [Template] = []
    var sessions: [SessionRecord] = []
    var drawer: Drawer?
    var drawerSide: DrawerSide = .right
    var insightsDay: Date = Calendar.current.startOfDay(for: Date())
    var isFormatBarVisible = false
    var copiedSummary = false
    var showTaskInMenuBar: Bool
    var savedFlash = false

    // MARK: Wiring (not observed)

    @ObservationIgnored let store: FocusStore
    @ObservationIgnored let editor = EditorBridge()
    /// Called by `toggleDrawer`; the panel controller owns the window frame and answers.
    @ObservationIgnored var onDrawerRequest: ((Drawer) -> Void)?
    /// Called by the header's Hide button.
    @ObservationIgnored var onHideRequest: (() -> Void)?
    /// Called after any change the menu bar or a snapshot needs to see.
    @ObservationIgnored var onStateChanged: (() -> Void)?
    @ObservationIgnored var onTemplatesChanged: (() -> Void)?
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var flashTask: Task<Void, Never>?
    @ObservationIgnored private var copyTask: Task<Void, Never>?

    init(store: FocusStore) {
        self.store = store
        self.state = store.loadState()
        self.notes = store.loadNotes().filter { !$0.isEmpty }
        self.templates = store.loadTemplates()
        self.sessions = store.loadSessions()
        let saved = UserDefaults.standard.object(forKey: "ShowTaskInMenuBar") as? Bool
        self.showTaskInMenuBar = saved ?? true
    }

    // MARK: Clock

    func startTicking() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        let date = Date()
        now = date
        if let record = TimerEngine.completeIfNeeded(&state, now: date.timeIntervalSince1970) {
            archive(record)
            state.updatedAt = date.timeIntervalSince1970
            store.saveState(state)
            NSSound(named: NSSound.Name("Glass"))?.play()
            NSApp.requestUserAttention(.criticalRequest)
        }
        onStateChanged?()
    }

    var isRunning: Bool { TimerMath.isRunning(state) }
    var isTimerMode: Bool { state.isTimerMode }
    /// True after a Timer reached zero and until the next Start or Reset.
    var isDone: Bool { state.completedAt != nil }

    func displayTime(at date: Date) -> Double {
        TimerMath.displayTime(state, now: date.timeIntervalSince1970)
    }

    /// The in-progress session for Insights, or nil when there is nothing live.
    var liveSession: LiveSession? {
        TimerEngine.liveSession(state, now: now.timeIntervalSince1970)
    }

    // MARK: Timer actions

    func toggleTimer() {
        let timestamp = Date().timeIntervalSince1970
        TimerEngine.toggle(&state, now: timestamp)
        now = Date()
        persistNow()
    }

    /// Reset Session (⌘R): archive the current Session, then open a blank panel.
    func resetSession() {
        flushPendingEdits()
        let timestamp = Date().timeIntervalSince1970
        if let record = TimerEngine.reset(&state, now: timestamp) { archive(record) }
        now = Date()
        persistNow()
        clampInsightsDay()
        notes = store.loadNotes().filter { !$0.isEmpty }
    }

    /// The soft system tick that confirms an interruption was logged.
    static let interruptSoundName = NSSound.Name("Tink")

    func logInterruption() {
        TimerEngine.logInterruption(&state)
        persistNow()
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        NSSound(named: Self.interruptSoundName)?.play()
    }

    func setMode(_ mode: SessionState.Mode) {
        guard state.mode != mode.rawValue else { return }
        flushPendingEdits()
        let timestamp = Date().timeIntervalSince1970
        if let record = TimerEngine.setMode(&state, to: mode, now: timestamp) { archive(record) }
        now = Date()
        persistNow()
    }

    func setPreset(minutes: Int) {
        TimerEngine.setPreset(&state, minutes: minutes)
        now = Date()
        persistNow()
    }

    // MARK: Task and Context (autosave)

    var focusText: String {
        get { state.focus }
        set { setFocus(newValue) }
    }

    var detailText: String {
        get { state.detail }
        set { setDetail(newValue) }
    }

    func setFocus(_ text: String) {
        guard state.focus != text else { return }
        state.focus = text
        scheduleSave()
    }

    func setDetail(_ text: String) {
        guard state.detail != text else { return }
        state.detail = text
        scheduleSave()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, !Task.isCancelled else { return }
            self.saveNow()
        }
    }

    /// Writes state immediately and lets the active Session follow the text being typed.
    func saveNow(flash: Bool = false) {
        state.updatedAt = Date().timeIntervalSince1970
        store.saveState(state)
        autoSaveCurrentNote()
        if flash {
            savedFlash = true
            flashTask?.cancel()
            flashTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(1200))
                guard let self, !Task.isCancelled else { return }
                self.savedFlash = false
            }
        }
        onStateChanged?()
    }

    /// Save Note (⌘S): persist everything right now and show a brief "Saved" in the status line.
    func saveExplicitly() {
        saveTask?.cancel()
        saveNow(flash: true)
    }

    func flushPendingEdits() {
        saveTask?.cancel()
        saveNow()
    }

    private func persistNow() {
        state.updatedAt = Date().timeIntervalSince1970
        store.saveState(state)
        onStateChanged?()
    }

    /// The active note follows the panel as you type: typing creates or updates one SavedNote.
    private func autoSaveCurrentNote() {
        let title = state.focus.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = state.detail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty || !detail.isEmpty else { return }

        var stored = store.loadNotes()
        let cleanTitle = Humanize.cleanTitle(title: title, detail: detail)
        let timestamp = Date().timeIntervalSince1970
        if let id = state.noteID, let index = stored.firstIndex(where: { $0.id == id }) {
            guard stored[index].title != cleanTitle || stored[index].detail != detail else { return }
            var updated = stored.remove(at: index)
            updated.title = cleanTitle
            updated.detail = detail
            updated.savedAt = timestamp
            // The list is newest first; keep the saved time and the row order in step.
            stored.insert(updated, at: 0)
        } else {
            let note = SavedNote(id: UUID().uuidString, title: cleanTitle, detail: detail, savedAt: timestamp)
            stored.insert(note, at: 0)
            state.noteID = note.id
            state.updatedAt = timestamp
            store.saveState(state)
        }
        store.saveNotes(stored)
        notes = stored.filter { !$0.isEmpty }
    }

    // MARK: Sessions drawer actions

    /// Load a saved Session into the panel.
    func loadNote(_ note: SavedNote) {
        flushPendingEdits()
        state.focus = note.title
        state.detail = note.detail
        state.noteID = note.id
        now = Date()
        persistNow()
    }

    func deleteNote(_ note: SavedNote) {
        saveTask?.cancel()
        var stored = store.loadNotes()
        stored.removeAll { $0.id == note.id }
        store.saveNotes(stored)
        notes = stored.filter { !$0.isEmpty }
        if state.noteID == note.id {
            state.noteID = nil
            persistNow()
        }
    }

    /// New Session (⇧⌘N): save the current Session if it has time, then clear the panel.
    func newSession() {
        flushPendingEdits()
        let timestamp = Date().timeIntervalSince1970
        if let record = TimerEngine.reset(&state, now: timestamp) { archive(record) }
        now = Date()
        persistNow()
        clampInsightsDay()
        notes = store.loadNotes().filter { !$0.isEmpty }
    }

    var activeNoteID: String? { state.noteID }

    // MARK: Templates

    func startTemplate(_ template: Template) {
        flushPendingEdits()
        let timestamp = Date().timeIntervalSince1970
        let elapsed = TimerMath.elapsed(state, now: timestamp)
        if state.completedAt == nil, elapsed >= 1 {
            archive(SessionRecord(
                focus: state.focus, detail: state.detail, seconds: elapsed, mode: state.mode,
                target: state.isTimerMode ? state.target : nil, interruptions: state.interruptions,
                endedAt: Date(timeIntervalSince1970: timestamp)))
        }
        state.focus = template.title
        state.detail = template.detail
        state.setMode(template.isTimer ? .timer : .stopwatch)
        if let target = template.target { state.target = target }
        state.elapsed = 0
        state.interruptions = 0
        state.completedAt = nil
        state.runningSince = timestamp
        state.noteID = nil
        now = Date()
        persistNow()
        notes = store.loadNotes().filter { !$0.isEmpty }
    }

    /// Save Current as Template: adds a new Template or updates the one with the same name.
    @discardableResult
    func saveCurrentAsTemplate() -> Bool {
        let title = state.focus.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = state.detail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty || !detail.isEmpty else {
            NSSound.beep()
            return false
        }
        let name = Humanize.cleanTitle(title: title, detail: detail)
        var stored = store.loadTemplates()
        let cleanTitle = title.isEmpty ? name : title
        if let index = stored.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            stored[index].title = cleanTitle
            stored[index].detail = detail
            stored[index].mode = state.mode
            stored[index].target = state.isTimerMode ? state.target : nil
        } else {
            stored.append(Template(
                id: UUID().uuidString, name: name, title: cleanTitle, detail: detail,
                mode: state.mode, target: state.isTimerMode ? state.target : nil, pinned: true))
        }
        store.saveTemplates(stored)
        templates = stored
        NSSound(named: NSSound.Name("Pop"))?.play()
        onTemplatesChanged?()
        return true
    }

    // MARK: Insights

    var insights: DayInsights {
        Stats.dayInsights(sessions, on: insightsDay, live: liveSession, now: now)
    }

    var canGoToNextDay: Bool {
        insightsDay < Calendar.current.startOfDay(for: now)
    }

    func selectPreviousDay() {
        let calendar = Calendar.current
        guard let previous = calendar.date(byAdding: .day, value: -1, to: insightsDay) else { return }
        insightsDay = calendar.startOfDay(for: previous)
        copiedSummary = false
    }

    func selectNextDay() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard insightsDay < today, let next = calendar.date(byAdding: .day, value: 1, to: insightsDay) else { return }
        insightsDay = min(calendar.startOfDay(for: next), today)
        copiedSummary = false
    }

    func showToday() {
        insightsDay = Calendar.current.startOfDay(for: Date())
        copiedSummary = false
    }

    private func clampInsightsDay() {
        let today = Calendar.current.startOfDay(for: Date())
        if insightsDay > today { insightsDay = today }
    }

    func copySummary() {
        let markdown = Stats.summaryMarkdown(sessions, on: insightsDay, live: liveSession, now: now)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(markdown, forType: .string)
        copiedSummary = true
        copyTask?.cancel()
        copyTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard let self, !Task.isCancelled else { return }
            self.copiedSummary = false
        }
    }

    // MARK: Drawers and settings

    /// Asks the panel controller to open, switch, or close a drawer (it toggles the same one).
    func toggleDrawer(_ kind: Drawer) {
        onDrawerRequest?(kind)
    }

    /// The close button in a drawer header: asks the controller to close whichever drawer is open.
    func closeDrawer() {
        if let drawer { onDrawerRequest?(drawer) }
    }

    func hidePanel() {
        onHideRequest?()
    }

    func setShowTaskInMenuBar(_ on: Bool) {
        showTaskInMenuBar = on
        UserDefaults.standard.set(on, forKey: "ShowTaskInMenuBar")
        onStateChanged?()
    }

    func toggleFormatBar() {
        isFormatBarVisible.toggle()
    }

    // MARK: Formatting actions (format bar and Edit menu)

    func formatLine(_ prefix: LinePrefix) { editor.toggleLine?(prefix) }
    func formatHeading() { editor.cycleHeading?() }
    func formatInline(_ marker: String) { editor.toggleInline?(marker) }

    // MARK: Snapshots and self-test

    /// Swaps in prepared data for a snapshot state. Only call on an isolated `--support-dir` store.
    func loadForTesting(state: SessionState, notes: [SavedNote], sessions: [SessionRecord]) {
        // Refuse to touch a real store: snapshots, the demo and the self-test run isolated.
        guard CommandLine.arguments.contains("--support-dir") else { return }
        saveTask?.cancel()
        self.state = state
        self.notes = notes
        self.sessions = sessions
        self.now = Date()
        store.saveState(state)
        store.saveNotes(notes)
        store.saveSessions(sessions)
    }

    // MARK: Lifecycle

    func archive(_ record: SessionRecord) {
        store.appendSession(record)
        sessions = store.loadSessions()
    }

    /// Quit: finish any debounced save so nothing typed in the last 300 ms is lost.
    func prepareForTermination() {
        saveTask?.cancel()
        state.updatedAt = Date().timeIntervalSince1970
        store.saveState(state)
        autoSaveCurrentNote()
    }
}

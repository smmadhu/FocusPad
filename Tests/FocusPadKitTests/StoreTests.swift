import Foundation
import Testing
@testable import FocusPadKit

@Suite("Store and persistence")
struct StoreTests {
    private func tempStore() -> (FocusStore, URL) {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appending(path: "FocusPadTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        return (FocusStore(supportDir: dir), dir)
    }

    @Test("State round-trips through focus.json")
    func stateRoundTrip() {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        var state = SessionState(focus: "Fix auth", detail: "• notes", mode: "timer", target: 1_500)
        state.elapsed = 42
        state.runningSince = 1_000
        state.interruptions = 2
        state.noteID = "n1"
        store.saveState(state)
        #expect(store.loadState() == state)
    }

    @Test("A v1 focus.json (no optionals, integer values) still loads")
    func v1StateCompatibility() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let v1 = """
        {
          "detail" : "line one",
          "elapsed" : 12,
          "focus" : "Old task",
          "interruptions" : 1,
          "mode" : "timer",
          "target" : 1500,
          "updatedAt" : 1700000000
        }
        """
        try v1.write(to: store.stateURL, atomically: true, encoding: .utf8)
        let state = store.loadState()
        #expect(state.focus == "Old task")
        #expect(state.detail == "line one")
        #expect(state.elapsed == 12)
        #expect(state.target == 1_500)
        #expect(state.completedAt == nil)
        #expect(state.noteID == nil)
        #expect(state.interruptions == 1)
    }

    @Test("Empty or broken files fall back to defaults")
    func brokenFiles() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(store.loadState() == SessionState())
        #expect(store.loadSessions().isEmpty)
        #expect(store.loadNotes().isEmpty)
        try "{not json".write(to: store.stateURL, atomically: true, encoding: .utf8)
        try "oops".write(to: store.sessionsURL, atomically: true, encoding: .utf8)
        #expect(store.loadState() == SessionState())
        #expect(store.loadSessions().isEmpty)
    }

    @Test("A garbage focus.json opens as a blank default state (TC-27.2)")
    func garbageFocusJson() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        try "garbage".write(to: store.stateURL, atomically: true, encoding: .utf8)
        #expect(store.loadState() == SessionState())
        // The corrupt bytes stay untouched until the next save (open question #6, no .bak).
        #expect(try String(contentsOf: store.stateURL, encoding: .utf8) == "garbage")
        var state = store.loadState()
        state.focus = "Fresh"
        store.saveState(state)
        #expect(store.loadState().focus == "Fresh")
    }

    @Test("A minimal v1 focus.json with only focus, detail and elapsed takes defaults (TC-27.5)")
    func minimalV1StateUsesDefaults() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let v1 = """
        {"focus":"V1 task","detail":"• v1 context","elapsed":42}
        """
        try v1.write(to: store.stateURL, atomically: true, encoding: .utf8)
        let state = store.loadState()
        #expect(state.focus == "V1 task")
        #expect(state.detail == "• v1 context")
        #expect(state.elapsed == 42)
        #expect(state.mode == "stopwatch")
        #expect(state.target == 1_500)
        #expect(state.interruptions == 0)
        #expect(state.runningSince == nil)
        #expect(state.completedAt == nil)
        #expect(state.noteID == nil)
        #expect(state.updatedAt == 0)
    }

    @Test("Deleting or corrupting notes.json leaves an empty Sessions list (TC-27.4)")
    func missingOrCorruptNotes() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let notes = [SavedNote(id: "1", title: "Keep", detail: "ctx", savedAt: 100)]
        store.saveNotes(notes)
        #expect(store.loadNotes() == notes)

        try FileManager.default.removeItem(at: store.notesURL)
        #expect(store.loadNotes().isEmpty)

        try "garbage".write(to: store.notesURL, atomically: true, encoding: .utf8)
        #expect(store.loadNotes().isEmpty)
    }

    @Test("Corrupt templates.json is reseeded with the three defaults")
    func corruptTemplates() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        try "garbage".write(to: store.templatesURL, atomically: true, encoding: .utf8)
        let templates = store.loadTemplates()
        #expect(templates.map(\.id) == ["tpl-deep", "tpl-review", "tpl-care"])
        #expect(store.loadTemplates().count == 3)
    }

    @Test("Sessions append as JSON lines and read back in order")
    func sessionsAppend() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = SessionRecord(focus: "One", detail: "a", seconds: 90, mode: "timer", target: 1_500,
                                  interruptions: 1, endedAt: Date(timeIntervalSince1970: 1_700_000_000))
        let second = SessionRecord(focus: "Two", detail: "b", seconds: 30, mode: "stopwatch", target: nil,
                                   interruptions: 0, endedAt: Date(timeIntervalSince1970: 1_700_003_600))
        store.appendSession(first)
        store.appendSession(second)
        let loaded = store.loadSessions()
        #expect(loaded.count == 2)
        #expect(loaded[0] == first)
        #expect(loaded[1] == second)
        #expect(loaded[1].seconds == 30)
        #expect(loaded[1].target == nil)
        #expect(loaded[0].endedDate?.timeIntervalSince1970 == 1_700_000_000)
    }

    @Test("v1 sessions.jsonl lines with integer seconds and a bogus line load")
    func v1Sessions() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let jsonl = """
        {"detail":"d","endedAt":"2026-12-16T09:20:00Z","focus":"Fix flaky login test","interruptions":1,"mode":"timer","seconds":1500,"target":1500}
        garbage line
        {"endedAt":"2026-12-16T11:00:00Z","focus":"Deep work: API pagination","interruptions":0,"mode":"stopwatch","seconds":2400}
        """
        try jsonl.write(to: store.sessionsURL, atomically: true, encoding: .utf8)
        let loaded = store.loadSessions()
        #expect(loaded.count == 2)
        #expect(loaded[0].seconds == 1_500)
        #expect(loaded[0].interruptions == 1)
        #expect(loaded[1].target == nil)
        #expect(loaded[1].mode == "stopwatch")
    }

    @Test("Notes save and load, newest first as written")
    func notesRoundTrip() {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let notes = [
            SavedNote(id: "1", title: "Newest", detail: "b", savedAt: 200),
            SavedNote(id: "2", title: "Older", detail: "a", savedAt: 100),
        ]
        store.saveNotes(notes)
        #expect(store.loadNotes() == notes)
    }

    @Test("Legacy parking.json items import once as notes")
    func parkingImport() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let parking = """
        [{"id":"p1","text":"Call the bank","createdAt":1000},{"id":"p2","text":"Read RFC","createdAt":900}]
        """
        try parking.write(to: dir.appending(path: "parking.json"), atomically: true, encoding: .utf8)
        let notes = store.loadNotes()
        #expect(notes.map(\.title) == ["Call the bank", "Read RFC"])
        #expect(notes[0].id == "p1")
        #expect(store.loadNotes() == notes)
    }

    @Test("Templates seed once with the three defaults and persist edits")
    func templates() {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let templates = store.loadTemplates()
        #expect(templates.map(\.id) == ["tpl-deep", "tpl-review", "tpl-care"])
        #expect(templates.map(\.durationLabel) == ["50m", "25m", "stopwatch"])
        #expect(templates[0].detail.contains("One outcome"))
        #expect(FileManager.default.fileExists(atPath: store.templatesURL.path))

        var edited = templates
        edited.append(Template(name: "Writing", title: "Write post", detail: "Draft", mode: "timer", target: 45 * 60))
        store.saveTemplates(edited)
        let reloaded = store.loadTemplates()
        #expect(reloaded.count == 4)
        #expect(reloaded.last?.name == "Writing")
        #expect(reloaded.last?.durationLabel == "45m")
    }

    @Test("Template defaults fill in when missing by id or name")
    func templateDefaultsFillIn() throws {
        let (store, dir) = tempStore()
        defer { try? FileManager.default.removeItem(at: dir) }
        let partial = [Template(id: "tpl-deep", name: "Deep Work", title: "Deep Work", detail: "", mode: "timer", target: 3_000)]
        store.saveTemplates(partial)
        let loaded = store.loadTemplates()
        #expect(loaded.count == 3)
        #expect(loaded[0].detail.contains("One outcome"))
    }

    @Test("support-dir flag overrides the default folder")
    func supportDirArgument() {
        #expect(FocusStore.supportDir(arguments: ["FocusPad"]).path.hasSuffix("Application Support/FocusPad"))
        #expect(FocusStore.supportDir(arguments: ["FocusPad", "--support-dir", "/tmp/fp-test"]).path == "/tmp/fp-test")
        #expect(FocusStore.supportDir(arguments: ["FocusPad", "--support-dir"]).path.hasSuffix("Application Support/FocusPad"))
    }

    @Test("Saved note emptiness and titles")
    func noteHelpers() {
        #expect(SavedNote(title: "Untitled", detail: "  ", savedAt: 0).isEmpty)
        #expect(!SavedNote(title: "Untitled", detail: "Some text", savedAt: 0).isEmpty)
        #expect(!SavedNote(title: "Real title", detail: "", savedAt: 0).isEmpty)
        let empty = SessionRecord(focus: "  ", detail: nil, seconds: 5, mode: nil, target: nil, interruptions: nil, endedAt: "")
        #expect(empty.title == "Untitled")
        #expect(empty.endedDate == nil)
    }
}

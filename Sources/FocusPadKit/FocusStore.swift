import Foundation

/// Local storage in `~/Library/Application Support/FocusPad/`, compatible with v1:
///
///     focus.json      current Task, Context, Mode, Preset, clock and interruptions
///     sessions.jsonl  one SessionRecord per line
///     notes.json      saved Sessions shown in the Sessions drawer, newest first
///     templates.json  menu-bar Templates
///
/// Every read tolerates missing or broken files by falling back to defaults.
public final class FocusStore: Sendable {
    public let supportDir: URL

    public init(supportDir: URL = FocusStore.defaultSupportDir()) {
        self.supportDir = supportDir
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        migrateLegacyProIfNeeded()
    }

    // MARK: Locations

    public static func defaultSupportDir() -> URL {
        URL.applicationSupportDirectory.appending(path: "FocusPad", directoryHint: .isDirectory)
    }

    /// `--support-dir <path>` redirects every file (tests, snapshots, experiments).
    public static func supportDir(arguments: [String]) -> URL {
        if let index = arguments.firstIndex(of: "--support-dir"), index + 1 < arguments.count {
            return URL(fileURLWithPath: (arguments[index + 1] as NSString).expandingTildeInPath,
                       isDirectory: true)
        }
        return defaultSupportDir()
    }

    public var stateURL: URL { supportDir.appending(path: "focus.json") }
    public var sessionsURL: URL { supportDir.appending(path: "sessions.jsonl") }
    public var notesURL: URL { supportDir.appending(path: "notes.json") }
    public var templatesURL: URL { supportDir.appending(path: "templates.json") }
    public var pidURL: URL { supportDir.appending(path: "panel.pid") }

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private func write(_ data: Data, to url: URL) {
        try? data.write(to: url, options: .atomic)
    }

    // MARK: State

    public func loadState() -> SessionState {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? JSONDecoder().decode(SessionState.self, from: data)
        else { return SessionState() }
        return state
    }

    public func saveState(_ state: SessionState) {
        guard let data = try? encoder.encode(state) else { return }
        write(data, to: stateURL)
    }

    // MARK: Sessions

    public func loadSessions() -> [SessionRecord] {
        guard let data = try? Data(contentsOf: sessionsURL),
              let text = String(data: data, encoding: .utf8)
        else { return [] }
        let decoder = JSONDecoder()
        return text.split(separator: "\n").compactMap { line in
            try? decoder.decode(SessionRecord.self, from: Data(line.utf8))
        }
    }

    /// Replaces the whole sessions file (snapshots and tests only).
    public func saveSessions(_ records: [SessionRecord]) {
        let lines = records.compactMap { record -> String? in
            guard let data = try? JSONEncoder().encode(record) else { return nil }
            return String(data: data, encoding: .utf8)
        }
        try? (lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n"))
            .write(to: sessionsURL, atomically: true, encoding: .utf8)
    }

    public func appendSession(_ record: SessionRecord) {
        guard var line = String(data: (try? JSONEncoder().encode(record)) ?? Data(), encoding: .utf8) else { return }
        line += "\n"
        if let handle = try? FileHandle(forWritingTo: sessionsURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        } else {
            try? line.write(to: sessionsURL, atomically: true, encoding: .utf8)
        }
    }

    // MARK: Notes (Sessions drawer)

    private struct LegacyParkedItem: Codable {
        var id: String
        var text: String
        var createdAt: Double
    }

    public func loadNotes() -> [SavedNote] {
        if let data = try? Data(contentsOf: notesURL),
           let notes = try? JSONDecoder().decode([SavedNote].self, from: data) {
            return notes
        }
        // One-time import of the old parking-lot items.
        let legacyURL = supportDir.appending(path: "parking.json")
        if let data = try? Data(contentsOf: legacyURL),
           let legacy = try? JSONDecoder().decode([LegacyParkedItem].self, from: data) {
            let notes = legacy.map { SavedNote(id: $0.id, title: $0.text, detail: "", savedAt: $0.createdAt) }
            saveNotes(notes)
            return notes
        }
        return []
    }

    public func saveNotes(_ notes: [SavedNote]) {
        guard let data = try? encoder.encode(notes) else { return }
        write(data, to: notesURL)
    }

    // MARK: Templates

    public func loadTemplates() -> [Template] {
        guard let data = try? Data(contentsOf: templatesURL),
              var templates = try? JSONDecoder().decode([Template].self, from: data)
        else {
            let defaults = Template.defaults
            saveTemplates(defaults)
            return defaults
        }
        var changed = false
        for template in Template.defaults {
            if let index = templates.firstIndex(where: { $0.id == template.id }) {
                // Fill in fields an older build left empty.
                if templates[index].detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    templates[index].detail = template.detail
                    changed = true
                }
                if templates[index].title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    templates[index].title = template.title
                    changed = true
                }
            } else if !templates.contains(where: { $0.name.caseInsensitiveCompare(template.name) == .orderedSame }) {
                templates.append(template)
                changed = true
            }
        }
        if changed { saveTemplates(templates) }
        return templates
    }

    public func saveTemplates(_ templates: [Template]) {
        guard let data = try? encoder.encode(templates) else { return }
        write(data, to: templatesURL)
    }

    // MARK: Migration

    /// v1 had a separate Pro build in `FocusPadPro/`. When that folder has notes and this
    /// folder has none, bring the v1 files across once so nothing is lost.
    private func migrateLegacyProIfNeeded() {
        let fileManager = FileManager.default
        let parent = supportDir.deletingLastPathComponent()
        let legacy = parent.appending(path: "FocusPadPro", directoryHint: .isDirectory)
        let legacyNotes = legacy.appending(path: "notes.json")
        guard fileManager.fileExists(atPath: legacyNotes.path),
              !fileManager.fileExists(atPath: notesURL.path)
        else { return }
        for name in ["focus.json", "sessions.jsonl", "parking.json", "notes.json", "templates.json"] {
            let source = legacy.appending(path: name)
            let target = supportDir.appending(path: name)
            guard fileManager.fileExists(atPath: source.path) else { continue }
            if fileManager.fileExists(atPath: target.path) {
                try? fileManager.removeItem(at: target)
            }
            try? fileManager.copyItem(at: source, to: target)
        }
    }
}

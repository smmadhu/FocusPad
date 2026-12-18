import Foundation

/// Everything about the current session, saved to `focus.json`.
/// The field names and meanings match v1 so an existing FocusPad data folder keeps working.
public struct SessionState: Codable, Equatable, Sendable {
    public enum Mode: String, Codable, Sendable {
        case stopwatch, timer
    }

    public var focus: String
    public var detail: String
    /// `"stopwatch"` or `"timer"`.
    public var mode: String
    /// Countdown target in seconds (timer mode).
    public var target: Double
    /// Seconds already banked before the current run.
    public var elapsed: Double
    /// Epoch seconds when the current run started; nil while paused or idle.
    public var runningSince: Double?
    /// Epoch seconds when a timer reached zero; cleared on start or reset.
    public var completedAt: Double?
    public var interruptions: Int
    /// The `SavedNote` this session feeds while typing.
    public var noteID: String?
    public var updatedAt: Double

    public init(
        focus: String = "", detail: String = "", mode: String = "stopwatch",
        target: Double = 25 * 60, elapsed: Double = 0, runningSince: Double? = nil,
        completedAt: Double? = nil, interruptions: Int = 0, noteID: String? = nil,
        updatedAt: Double = 0
    ) {
        self.focus = focus
        self.detail = detail
        self.mode = mode
        self.target = target
        self.elapsed = elapsed
        self.runningSince = runningSince
        self.completedAt = completedAt
        self.interruptions = interruptions
        self.noteID = noteID
        self.updatedAt = updatedAt
    }

    /// Hand-written so files written by older builds (stopwatch only, missing fields) still load.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        focus = try c.decodeIfPresent(String.self, forKey: .focus) ?? ""
        detail = try c.decodeIfPresent(String.self, forKey: .detail) ?? ""
        mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "stopwatch"
        target = try c.decodeIfPresent(Double.self, forKey: .target) ?? 25 * 60
        elapsed = try c.decodeIfPresent(Double.self, forKey: .elapsed) ?? 0
        runningSince = try c.decodeIfPresent(Double.self, forKey: .runningSince)
        completedAt = try c.decodeIfPresent(Double.self, forKey: .completedAt)
        interruptions = try c.decodeIfPresent(Int.self, forKey: .interruptions) ?? 0
        noteID = try c.decodeIfPresent(String.self, forKey: .noteID)
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
    }

    public var modeValue: Mode { Mode(rawValue: mode) ?? .stopwatch }
    public var isTimerMode: Bool { mode == Mode.timer.rawValue }

    public mutating func setMode(_ newMode: Mode) { mode = newMode.rawValue }
}

/// One finished (or live) piece of work. Also the line format of `sessions.jsonl`.
public struct SessionRecord: Codable, Equatable, Sendable {
    public var focus: String?
    public var detail: String?
    public var seconds: Double
    public var mode: String?
    public var target: Double?
    public var interruptions: Int?
    public var endedAt: String

    public init(
        focus: String?, detail: String?, seconds: Double, mode: String?, target: Double?,
        interruptions: Int?, endedAt: String
    ) {
        self.focus = focus
        self.detail = detail
        self.seconds = seconds
        self.mode = mode
        self.target = target
        self.interruptions = interruptions
        self.endedAt = endedAt
    }

    public init(
        focus: String, detail: String, seconds: Double, mode: String, target: Double?,
        interruptions: Int, endedAt: Date
    ) {
        self.init(
            focus: focus, detail: detail, seconds: Double(Int(max(0, seconds).rounded())),
            mode: mode, target: target.map { Double(Int($0.rounded())) }, interruptions: interruptions,
            endedAt: ISO8601.string(endedAt))
    }

    public var endedDate: Date? { ISO8601.date(endedAt) }
    public var title: String {
        let trimmed = (focus ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled" : trimmed
    }
}

/// A saved session shown in the Sessions drawer (`notes.json`), newest first.
public struct SavedNote: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String
    public var savedAt: Double

    public init(id: String = UUID().uuidString, title: String, detail: String, savedAt: Double) {
        self.id = id
        self.title = title
        self.detail = detail
        self.savedAt = savedAt
    }

    /// True when the note has nothing worth listing.
    public var isEmpty: Bool {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        return (cleanTitle.isEmpty || cleanTitle == "Untitled") && cleanDetail.isEmpty
    }
}

/// A saved Task + Context + Mode + Preset started from the menu bar (`templates.json`).
public struct Template: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var title: String
    public var detail: String
    public var mode: String
    public var target: Double?
    public var pinned: Bool

    public init(
        id: String = UUID().uuidString, name: String, title: String, detail: String,
        mode: String, target: Double?, pinned: Bool = true
    ) {
        self.id = id
        self.name = name
        self.title = title
        self.detail = detail
        self.mode = mode
        self.target = target
        self.pinned = pinned
    }

    public var isTimer: Bool { mode == SessionState.Mode.timer.rawValue }

    /// `"50m"` for timers, `"stopwatch"` otherwise — the suffix in the menu.
    public var durationLabel: String {
        guard isTimer, let target else { return "stopwatch" }
        return "\(Int((target / 60).rounded()))m"
    }

    public static let deepWork = Template(
        id: "tpl-deep", name: "Deep Work", title: "Deep Work",
        detail: """
        • One outcome for this block
        1. First concrete step
        2. Second step
        ☐ Verify before the timer ends
        """,
        mode: "timer", target: 50 * 60, pinned: true)

    public static let codeReview = Template(
        id: "tpl-review", name: "Code Review", title: "Code Review",
        detail: """
        • Read the diff end to end
        1. Correctness
        2. Tests and edge cases
        ☐ Leave one actionable comment
        """,
        mode: "timer", target: 25 * 60, pinned: true)

    public static let personalCare = Template(
        id: "tpl-care", name: "Personal Care", title: "Personal Care",
        detail: """
        ☐ Drink water
        ☐ Protein intake
        ☐ Exercise 20 min
        ☐ Stretch and reset
        ☐ Log how you feel
        """,
        mode: "stopwatch", target: nil, pinned: true)

    public static let defaults: [Template] = [.deepWork, .codeReview, .personalCare]
}

/// ISO-8601 timestamps, the format v1 wrote in `sessions.jsonl`.
public enum ISO8601 {
    public static func string(_ date: Date, fractional: Bool = false) -> String {
        let formatter = ISO8601DateFormatter()
        if fractional { formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds] }
        return formatter.string(from: date)
    }

    public static func date(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string)
    }
}

/// The presets offered by the Timer, in minutes.
public enum Presets {
    public static let minutes = [5, 15, 25, 50, 90]
    public static let defaultMinutes = 25

    /// The preset closest to a target, so an arbitrary target still shows a menu value.
    public static func nearestMinutes(to target: Double) -> Int {
        let minutes = Int((target / 60).rounded())
        return Self.minutes.min(by: { abs($0 - minutes) < abs($1 - minutes) }) ?? defaultMinutes
    }
}

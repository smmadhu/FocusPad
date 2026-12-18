import Foundation

/// The in-progress session as the Insights drawer shows it.
public struct LiveSession: Equatable, Sendable {
    public var title: String
    public var seconds: Double
    public var interruptions: Int
    public var isRunning: Bool

    public init(title: String, seconds: Double, interruptions: Int, isRunning: Bool) {
        self.title = title
        self.seconds = seconds
        self.interruptions = interruptions
        self.isRunning = isRunning
    }
}

/// Clock strings and human labels. Pure functions with explicit inputs so tests are stable.
public enum ClockFormat {
    /// `mm:ss`, or `h:mm:ss` from one hour up. `25:00`, `09:47`, `1:10:54`.
    public static func clock(_ seconds: Double) -> String {
        let total = Int(max(0, seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// `1h 23m`, `45m`, `12s`, `0m`.
    public static func duration(_ seconds: Double) -> String {
        let total = Int(max(0, seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m" }
        return total > 0 ? "\(total)s" : "0m"
    }
}

public enum Humanize {
    /// Words split on whitespace; empty text has zero.
    public static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    /// "just now" under 15 s, then `5m ago`, `2h ago`, `1d ago`.
    public static func relativeTime(_ timestamp: Double, now: Double) -> String {
        let delta = max(0, now - timestamp)
        if delta < 15 { return "just now" }
        if delta < 60 { return "\(Int(delta))s ago" }
        if delta < 3600 { return "\(Int(delta / 60))m ago" }
        if delta < 86_400 { return "\(Int(delta / 3600))h ago" }
        return "\(Int(delta / 86_400))d ago"
    }

    /// "Today", "Yesterday", or `Wed 16 Dec`.
    public static func dayLabel(for date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return shortDate(date, calendar: calendar)
    }

    /// `Wed 16 Dec` in the current locale, falling back to an English style.
    public static func shortDate(_ date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE d MMM"
        return formatter.string(from: date)
    }

    /// Clock time of day, `11:00` (24-hour, stable across locales).
    public static func timeOfDay(_ date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    /// A task title trimmed to one line; falls back to the first Context line, then "Untitled".
    public static func cleanTitle(title: String, detail: String) -> String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanTitle.isEmpty { return cleanTitle }
        let firstLine = detail.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Untitled" }
        return String(trimmed.prefix(60))
    }
}

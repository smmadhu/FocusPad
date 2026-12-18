import Foundation

/// One column of the seven-day chart.
public struct DayBucket: Equatable, Sendable {
    public let date: Date
    public let label: String
    public let seconds: Double

    public init(date: Date, label: String, seconds: Double) {
        self.date = date
        self.label = label
        self.seconds = seconds
    }
}

/// One row in the Insights session list.
public struct InsightsRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let timeLabel: String
    public let title: String
    public let seconds: Double
    public let durationLabel: String
    public let interruptions: Int
    public let isLive: Bool

    public init(
        id: String, timeLabel: String, title: String, seconds: Double, durationLabel: String,
        interruptions: Int, isLive: Bool
    ) {
        self.id = id
        self.timeLabel = timeLabel
        self.title = title
        self.seconds = seconds
        self.durationLabel = durationLabel
        self.interruptions = interruptions
        self.isLive = isLive
    }
}

/// Everything the Insights drawer shows for the selected day.
public struct DayInsights: Equatable, Sendable {
    public let focusSeconds: Double
    public let focusLabel: String
    public let sessionCount: Int
    public let interruptionCount: Int
    public let rows: [InsightsRow]
    public let isToday: Bool
    public let dateLabel: String
    public let listTitle: String
    public let isEmpty: Bool

    public init(
        focusSeconds: Double, focusLabel: String, sessionCount: Int, interruptionCount: Int,
        rows: [InsightsRow], isToday: Bool, dateLabel: String, listTitle: String, isEmpty: Bool
    ) {
        self.focusSeconds = focusSeconds
        self.focusLabel = focusLabel
        self.sessionCount = sessionCount
        self.interruptionCount = interruptionCount
        self.rows = rows
        self.isToday = isToday
        self.dateLabel = dateLabel
        self.listTitle = listTitle
        self.isEmpty = isEmpty
    }
}

/// Day totals, the seven-day chart, and the Markdown summary.
public enum Stats {
    /// Finished sessions that ended on the given calendar day, oldest first.
    public static func sessions(
        _ records: [SessionRecord], on day: Date, calendar: Calendar = .current
    ) -> [SessionRecord] {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return records
            .filter { record in
                guard let date = record.endedDate else { return false }
                return date >= start && date < end
            }
            .sorted { ($0.endedDate ?? .distantPast) < ($1.endedDate ?? .distantPast) }
    }

    /// Seven buckets ending on the day of `now`, with weekday labels (`Fri` … `Thu`).
    public static func lastSevenDays(
        _ records: [SessionRecord], endingOn now: Date = Date(), calendar: Calendar = .current
    ) -> [DayBucket] {
        let today = calendar.startOfDay(for: now)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE"
        return (0..<7).reversed().compactMap { offset -> DayBucket? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let total = sessions(records, on: day, calendar: calendar).reduce(0) { $0 + $1.seconds }
            return DayBucket(date: day, label: formatter.string(from: day), seconds: total)
        }
    }

    /// Index of the selected day in `lastSevenDays`, if it falls inside the seven-day window.
    public static func bucketIndex(for day: Date, endingOn now: Date = Date(), calendar: Calendar = .current) -> Int? {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: day)
        let back = calendar.dateComponents([.day], from: target, to: today).day ?? 99
        return (0...6).contains(back) ? 6 - back : nil
    }

    public static func dayInsights(
        _ records: [SessionRecord], on day: Date, live: LiveSession? = nil, now: Date,
        calendar: Calendar = .current
    ) -> DayInsights {
        let today = calendar.startOfDay(for: now)
        let selected = calendar.startOfDay(for: day)
        let isToday = calendar.isDate(selected, inSameDayAs: today)
        let finished = sessions(records, on: selected, calendar: calendar)

        let liveSeconds = isToday ? (live?.seconds ?? 0) : 0
        let liveCounts = isToday && live != nil && liveSeconds >= 1
        let total = finished.reduce(0) { $0 + $1.seconds } + (liveCounts ? liveSeconds : 0)
        let interruptions = finished.reduce(0) { $0 + ($1.interruptions ?? 0) }
            + (isToday && live != nil ? (live?.interruptions ?? 0) : 0)

        var rows: [InsightsRow] = []
        if isToday, let live, liveCounts {
            rows.append(
                InsightsRow(
                    id: "live",
                    timeLabel: live.isRunning ? "now" : "paused",
                    title: live.title.isEmpty ? "Untitled" : live.title, seconds: liveSeconds,
                    durationLabel: ClockFormat.duration(liveSeconds),
                    interruptions: live.interruptions, isLive: true))
        }
        for (index, record) in finished.reversed().enumerated() {
            let time = record.endedDate.map { Humanize.timeOfDay($0, calendar: calendar) } ?? "—"
            rows.append(
                InsightsRow(
                    id: "row-\(index)-\(record.endedAt)",
                    timeLabel: time, title: record.title, seconds: record.seconds,
                    durationLabel: ClockFormat.duration(record.seconds),
                    interruptions: record.interruptions ?? 0, isLive: false))
        }

        let label = Humanize.dayLabel(for: selected, now: now, calendar: calendar)
        return DayInsights(
            focusSeconds: total,
            focusLabel: ClockFormat.duration(total),
            sessionCount: finished.count + (liveCounts ? 1 : 0),
            interruptionCount: interruptions,
            rows: rows,
            isToday: isToday,
            dateLabel: label,
            listTitle: isToday ? "Sessions today" : "Sessions · \(Humanize.shortDate(selected, calendar: calendar))",
            isEmpty: rows.isEmpty)
    }

    /// Markdown block for Copy Summary.
    public static func summaryMarkdown(
        _ records: [SessionRecord], on day: Date, live: LiveSession? = nil, now: Date,
        calendar: Calendar = .current
    ) -> String {
        let insights = dayInsights(records, on: day, live: live, now: now, calendar: calendar)
        let heading = "Focus summary · \(Humanize.dayLabel(for: calendar.startOfDay(for: day), now: now, calendar: calendar))"
        var lines = [
            "# \(heading)",
            "- Focus: \(insights.focusLabel)",
            "- Sessions: \(insights.sessionCount)",
            "- Interruptions: \(insights.interruptionCount)",
            "",
            "## Sessions",
        ]
        if insights.rows.isEmpty {
            lines.append("- No sessions logged")
        }
        for row in insights.rows {
            let bolts = row.interruptions > 0 ? " · \(row.interruptions) interruption\(row.interruptions == 1 ? "" : "s")" : ""
            lines.append("- \(row.timeLabel) · \(row.title) · \(row.durationLabel)\(bolts)")
        }
        return lines.joined(separator: "\n")
    }
}

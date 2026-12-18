import Foundation
import Testing
@testable import FocusPadKit

private func utcCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    utcCalendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite("Clock and human formatting")
struct FormatTests {
    @Test("Clock shows mm:ss under an hour and h:mm:ss above")
    func clock() {
        #expect(ClockFormat.clock(0) == "00:00")
        #expect(ClockFormat.clock(587) == "09:47")
        #expect(ClockFormat.clock(1_500) == "25:00")
        #expect(ClockFormat.clock(3_599) == "59:59")
        #expect(ClockFormat.clock(3_600) == "1:00:00")
        #expect(ClockFormat.clock(4_254) == "1:10:54")
        #expect(ClockFormat.clock(-5) == "00:00")
    }

    @Test("Duration labels hours and minutes")
    func duration() {
        #expect(ClockFormat.duration(0) == "0m")
        #expect(ClockFormat.duration(30) == "30s")
        #expect(ClockFormat.duration(60) == "1m")
        #expect(ClockFormat.duration(45 * 60) == "45m")
        #expect(ClockFormat.duration(90 * 60) == "1h 30m")
        #expect(ClockFormat.duration(83 * 60) == "1h 23m")
    }

    @Test("Word count splits on whitespace")
    func words() {
        #expect(Humanize.wordCount("") == 0)
        #expect(Humanize.wordCount("   \n\t ") == 0)
        #expect(Humanize.wordCount("One task. One screen.") == 4)
        #expect(Humanize.wordCount("a\nb  c") == 3)
    }

    @Test("Relative time")
    func relative() {
        let now = 10_000.0
        #expect(Humanize.relativeTime(now - 5, now: now) == "just now")
        #expect(Humanize.relativeTime(now - 40, now: now) == "40s ago")
        #expect(Humanize.relativeTime(now - 300, now: now) == "5m ago")
        #expect(Humanize.relativeTime(now - 2 * 3600, now: now) == "2h ago")
        #expect(Humanize.relativeTime(now - 26 * 3600, now: now) == "1d ago")
        #expect(Humanize.relativeTime(now + 50, now: now) == "just now")
    }

    @Test("Day labels")
    func dayLabels() {
        let calendar = utcCalendar()
        let now = date(2026, 12, 18, 10)
        #expect(Humanize.dayLabel(for: date(2026, 12, 18, 1), now: now, calendar: calendar) == "Today")
        #expect(Humanize.dayLabel(for: date(2026, 12, 17, 23), now: now, calendar: calendar) == "Yesterday")
        #expect(Humanize.dayLabel(for: date(2026, 12, 16), now: now, calendar: calendar) == "Wed 16 Dec")
        #expect(Humanize.timeOfDay(date(2026, 12, 18, 9, 5), calendar: calendar) == "09:05")
        #expect(Humanize.shortDate(date(2026, 12, 16), calendar: calendar) == "Wed 16 Dec")
    }

    @Test("Clean title falls back to the first Context line")
    func cleanTitle() {
        #expect(Humanize.cleanTitle(title: "  Fix auth  ", detail: "x") == "Fix auth")
        #expect(Humanize.cleanTitle(title: "", detail: "First line\nsecond") == "First line")
        #expect(Humanize.cleanTitle(title: " ", detail: "   \nsecond") == "Untitled")
        let long = String(repeating: "a", count: 80)
        #expect(Humanize.cleanTitle(title: "", detail: long).count == 60)
    }
}

@Suite("Insights stats")
struct StatsTests {
    let calendar = utcCalendar()

    private func record(_ title: String, minutes: Double, day: Date, hour: Int = 10,
                        interruptions: Int = 0) -> SessionRecord {
        let ended = utcCalendar().date(byAdding: .hour, value: hour, to: day) ?? day
        return SessionRecord(
            focus: title, detail: "", seconds: minutes * 60, mode: "timer", target: minutes * 60,
            interruptions: interruptions, endedAt: ended)
    }

    @Test("Sessions bucket by local day, oldest first")
    func sessionsByDay() {
        let day = date(2026, 12, 18, 0)
        let previous = date(2026, 12, 17, 0)
        let records = [
            record("Evening", minutes: 20, day: day, hour: 18),
            record("Morning", minutes: 40, day: day, hour: 9),
            record("Yesterday", minutes: 30, day: previous, hour: 11),
        ]
        let todays = Stats.sessions(records, on: day, calendar: calendar)
        #expect(todays.map(\.title) == ["Morning", "Evening"])
    }

    @Test("Seven-day buckets end today with weekday labels")
    func sevenDays() {
        let now = date(2026, 12, 18, 12) // Friday
        let records = [
            record("Today", minutes: 65, day: date(2026, 12, 18, 0), hour: 9),
            record("Two days ago", minutes: 30, day: date(2026, 12, 16, 0), hour: 9),
            record("Too old", minutes: 60, day: date(2026, 12, 1, 0), hour: 9),
        ]
        let buckets = Stats.lastSevenDays(records, endingOn: now, calendar: calendar)
        #expect(buckets.count == 7)
        #expect(buckets.map(\.label) == ["Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri"])
        #expect(buckets.last?.seconds == 3_900.0)
        #expect(buckets[4].seconds == 1_800.0)
        #expect(buckets[0].seconds == 0.0)
        #expect(Stats.bucketIndex(for: date(2026, 12, 18), endingOn: now, calendar: calendar) == 6)
        #expect(Stats.bucketIndex(for: date(2026, 12, 16), endingOn: now, calendar: calendar) == 4)
        #expect(Stats.bucketIndex(for: date(2026, 12, 1), endingOn: now, calendar: calendar) == nil)
    }

    @Test("Day insights add the live session only for today")
    func insightsWithLive() {
        let now = date(2026, 12, 18, 14)
        let today = calendar.startOfDay(for: now)
        let records = [
            record("Morning", minutes: 40, day: today, hour: 9, interruptions: 1),
            record("Midday", minutes: 25, day: today, hour: 11, interruptions: 0),
        ]
        let live = LiveSession(title: "Current task", seconds: 18 * 60, interruptions: 2, isRunning: true)
        let todayInsights = Stats.dayInsights(records, on: today, live: live, now: now, calendar: calendar)
        #expect(todayInsights.focusSeconds == 83 * 60)
        #expect(todayInsights.focusLabel == "1h 23m")
        #expect(todayInsights.sessionCount == 3)
        #expect(todayInsights.interruptionCount == 3)
        #expect(todayInsights.rows.count == 3)
        #expect(todayInsights.rows.first?.isLive == true)
        #expect(todayInsights.rows.first?.timeLabel == "now")
        #expect(todayInsights.rows.first?.title == "Current task")
        #expect(todayInsights.rows.dropFirst().map(\.title) == ["Midday", "Morning"])
        #expect(todayInsights.dateLabel == "Today")
        #expect(todayInsights.listTitle == "Sessions today")
        #expect(!todayInsights.isEmpty)

        // A paused live session says so.
        let paused = LiveSession(title: "Current task", seconds: 120, interruptions: 0, isRunning: false)
        let pausedInsights = Stats.dayInsights(records, on: today, live: paused, now: now, calendar: calendar)
        #expect(pausedInsights.rows.first?.timeLabel == "paused")

        // Yesterday ignores the live session.
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let yesterdayInsights = Stats.dayInsights(records, on: yesterday, live: live, now: now, calendar: calendar)
        #expect(yesterdayInsights.focusSeconds == 0)
        #expect(yesterdayInsights.sessionCount == 0)
        #expect(yesterdayInsights.rows.isEmpty)
        #expect(yesterdayInsights.isEmpty)
        #expect(yesterdayInsights.dateLabel == "Yesterday")
    }

    @Test("A live session under a second does not count as a session")
    func liveUnderOneSecond() {
        let now = date(2026, 12, 18, 14)
        let today = calendar.startOfDay(for: now)
        let live = LiveSession(title: "Just started", seconds: 0.4, interruptions: 0, isRunning: true)
        let insights = Stats.dayInsights([], on: today, live: live, now: now, calendar: calendar)
        #expect(insights.sessionCount == 0)
        #expect(insights.rows.isEmpty)
    }

    @Test("Summary Markdown lists totals and sessions")
    func summary() {
        let now = date(2026, 12, 18, 14)
        let today = calendar.startOfDay(for: now)
        let records = [record("Morning", minutes: 40, day: today, hour: 9, interruptions: 1)]
        let live = LiveSession(title: "Current task", seconds: 18 * 60, interruptions: 0, isRunning: true)
        let markdown = Stats.summaryMarkdown(records, on: today, live: live, now: now, calendar: calendar)
        #expect(markdown.contains("# Focus summary · Today"))
        #expect(markdown.contains("- Focus: 58m"))
        #expect(markdown.contains("- Sessions: 2"))
        #expect(markdown.contains("- Interruptions: 1"))
        #expect(markdown.contains("- now · Current task · 18m"))
        #expect(markdown.contains("- 09:00 · Morning · 40m · 1 interruption"))

        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let empty = Stats.summaryMarkdown([], on: yesterday, live: live, now: now, calendar: calendar)
        #expect(empty.contains("# Focus summary · Yesterday"))
        #expect(empty.contains("No sessions logged"))
    }
}

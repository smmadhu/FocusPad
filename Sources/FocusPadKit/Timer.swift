import Foundation

/// Read-only clock math. All times are epoch seconds so everything is testable without a clock.
public enum TimerMath {
    public static func isRunning(_ state: SessionState) -> Bool { state.runningSince != nil }

    /// Seconds counted so far, including the current running stretch.
    public static func elapsed(_ state: SessionState, now: Double) -> Double {
        state.elapsed + (state.runningSince.map { max(0, now - $0) } ?? 0)
    }

    /// Seconds left on a countdown (never below zero).
    public static func remaining(_ state: SessionState, now: Double) -> Double {
        max(0, state.target - elapsed(state, now: now))
    }

    /// What the big clock shows: time left for a Timer, time spent for a Stopwatch.
    public static func displayTime(_ state: SessionState, now: Double) -> Double {
        state.isTimerMode ? remaining(state, now: now) : elapsed(state, now: now)
    }

    /// Timer progress from 0 (fresh) to 1 (done). Stopwatch has no progress.
    public static func progress(_ state: SessionState, now: Double) -> Double {
        guard state.isTimerMode, state.target > 0 else { return 0 }
        return min(1, max(0, elapsed(state, now: now) / state.target))
    }

    /// True at the first tick where a running Timer has nothing left.
    public static func shouldComplete(_ state: SessionState, now: Double) -> Bool {
        state.isTimerMode && isRunning(state) && remaining(state, now: now) <= 0
    }
}

/// Every state change of the stopwatch/timer, as pure functions.
/// Mutating helpers return the SessionRecord to archive, if any, so callers only persist.
public enum TimerEngine {
    /// Starts (or resumes) from the current elapsed value. A finished Timer starts over.
    public static func start(_ state: inout SessionState, now: Double) {
        guard state.runningSince == nil else { return }
        if state.isTimerMode, TimerMath.remaining(state, now: now) <= 0.5 {
            state.elapsed = 0
        }
        state.completedAt = nil
        state.runningSince = now
    }

    public static func pause(_ state: inout SessionState, now: Double) {
        guard let since = state.runningSince else { return }
        state.elapsed += max(0, now - since)
        state.runningSince = nil
    }

    /// Returns true when the clock is now running.
    @discardableResult
    public static func toggle(_ state: inout SessionState, now: Double) -> Bool {
        if TimerMath.isRunning(state) {
            pause(&state, now: now)
            return false
        }
        start(&state, now: now)
        return true
    }

    /// Finishes a Timer that reached zero. Returns the record to append, once.
    @discardableResult
    public static func completeIfNeeded(_ state: inout SessionState, now: Double) -> SessionRecord? {
        guard TimerMath.shouldComplete(state, now: now) else { return nil }
        state.elapsed = state.target
        state.runningSince = nil
        state.completedAt = now
        return SessionRecord(
            focus: state.focus, detail: state.detail, seconds: state.target, mode: state.mode,
            target: state.target, interruptions: state.interruptions, endedAt: Date(timeIntervalSince1970: now))
    }

    /// Reset Session: archives a live session of at least one second, then opens a blank panel.
    @discardableResult
    public static func reset(_ state: inout SessionState, now: Double) -> SessionRecord? {
        let total = TimerMath.elapsed(state, now: now)
        var archived: SessionRecord?
        if state.completedAt == nil, total >= 1 {
            archived = SessionRecord(
                focus: state.focus, detail: state.detail, seconds: total,
                mode: state.isTimerMode ? SessionState.Mode.timer.rawValue : SessionState.Mode.stopwatch.rawValue,
                target: state.isTimerMode ? state.target : nil, interruptions: state.interruptions,
                endedAt: Date(timeIntervalSince1970: now))
        }
        state.elapsed = 0
        state.runningSince = nil
        state.completedAt = nil
        state.interruptions = 0
        state.noteID = nil
        state.focus = ""
        state.detail = ""
        return archived
    }

    /// Switching Mode pauses the clock, archives a session of 60 s or more, and resets elapsed.
    @discardableResult
    public static func setMode(_ state: inout SessionState, to mode: SessionState.Mode, now: Double) -> SessionRecord? {
        guard state.mode != mode.rawValue else { return nil }
        pause(&state, now: now)
        let total = state.elapsed
        var archived: SessionRecord?
        if total >= 60 {
            archived = SessionRecord(
                focus: state.focus, detail: state.detail, seconds: total, mode: state.mode,
                target: state.isTimerMode ? state.target : nil, interruptions: state.interruptions,
                endedAt: Date(timeIntervalSince1970: now))
        }
        state.setMode(mode)
        state.elapsed = 0
        state.runningSince = nil
        state.completedAt = nil
        return archived
    }

    /// Choosing a Preset: when paused, the Timer starts fresh at the new target.
    public static func setPreset(_ state: inout SessionState, minutes: Int) {
        state.target = Double(minutes * 60)
        if state.runningSince == nil {
            state.elapsed = 0
            state.completedAt = nil
        }
    }

    @discardableResult
    public static func logInterruption(_ state: inout SessionState) -> Int {
        state.interruptions += 1
        return state.interruptions
    }

    /// The in-progress session as an Insights source, or nil when there is nothing live:
    /// today, not completed, and either running or at least one second banked.
    public static func liveSession(_ state: SessionState, now: Double) -> LiveSession? {
        guard state.completedAt == nil else { return nil }
        let total = TimerMath.elapsed(state, now: now)
        let running = TimerMath.isRunning(state)
        guard running || total >= 1 else { return nil }
        return LiveSession(
            title: state.focus, seconds: total, interruptions: state.interruptions, isRunning: running)
    }
}

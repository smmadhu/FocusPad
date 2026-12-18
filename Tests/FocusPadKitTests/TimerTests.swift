import Foundation
import Testing
@testable import FocusPadKit

@Suite("Timer math and engine")
struct TimerTests {
    @Test("Elapsed counts the running stretch")
    func elapsedRunning() {
        var state = SessionState(mode: "stopwatch")
        state.elapsed = 30
        state.runningSince = 1_000
        #expect(TimerMath.elapsed(state, now: 1_010) == 40)
        #expect(TimerMath.isRunning(state))
        #expect(TimerMath.displayTime(state, now: 1_010) == 40)
    }

    @Test("Paused state ignores the clock")
    func paused() {
        var state = SessionState(mode: "stopwatch")
        state.elapsed = 42
        #expect(TimerMath.elapsed(state, now: 9_999) == 42)
        #expect(!TimerMath.isRunning(state))
    }

    @Test("Timer counts down, clamps at zero and reports progress")
    func timerCountdown() {
        var state = SessionState(mode: "timer")
        state.target = 1_500
        state.runningSince = 100
        #expect(TimerMath.remaining(state, now: 400) == 1_200)
        #expect(TimerMath.displayTime(state, now: 400) == 1_200)
        #expect(abs(TimerMath.progress(state, now: 850) - 0.5) < 0.0001)
        #expect(TimerMath.remaining(state, now: 5_000) == 0)
        #expect(TimerMath.progress(state, now: 5_000) == 1)
        #expect(TimerMath.shouldComplete(state, now: 1_600))
        #expect(!TimerMath.shouldComplete(state, now: 1_599))
    }

    @Test("Stopwatch has no progress and never completes")
    func stopwatchNoProgress() {
        var state = SessionState(mode: "stopwatch")
        state.runningSince = 0
        #expect(TimerMath.progress(state, now: 100) == 0)
        #expect(!TimerMath.shouldComplete(state, now: 1_000_000))
    }

    @Test("Start, pause, resume keep elapsed continuous")
    func startPauseResume() {
        var state = SessionState(mode: "stopwatch")
        #expect(TimerEngine.toggle(&state, now: 100) == true)
        TimerEngine.pause(&state, now: 130)
        #expect(state.elapsed == 30)
        #expect(state.runningSince == nil)
        TimerEngine.start(&state, now: 200)
        #expect(TimerMath.elapsed(state, now: 215) == 45)
        // Starting again while running does nothing: the run still began at 200.
        TimerEngine.start(&state, now: 300)
        #expect(state.runningSince == 200)
        #expect(TimerMath.elapsed(state, now: 310) == 140)
    }

    @Test("Finishing a timer archives the session once")
    func completeTimer() {
        var state = SessionState(focus: "Write spec", detail: "notes", mode: "timer", target: 60)
        state.runningSince = 100
        state.interruptions = 2
        let record = TimerEngine.completeIfNeeded(&state, now: 200)
        #expect(record?.focus == "Write spec")
        #expect(record?.seconds == 60)
        #expect(record?.mode == "timer")
        #expect(record?.target == 60)
        #expect(record?.interruptions == 2)
        #expect(state.completedAt == 200)
        #expect(state.runningSince == nil)
        #expect(state.elapsed == 60)
        #expect(TimerEngine.completeIfNeeded(&state, now: 300) == nil)
    }

    @Test("Start after a finished timer starts over from the full target")
    func restartAfterFinish() {
        var state = SessionState(mode: "timer", target: 60)
        state.elapsed = 60
        state.completedAt = 50
        TimerEngine.start(&state, now: 100)
        #expect(state.elapsed == 0)
        #expect(state.completedAt == nil)
        #expect(state.runningSince == 100)
        #expect(TimerMath.remaining(state, now: 110) == 50)
    }

    @Test("Reset archives a live session and clears the panel")
    func resetArchives() {
        var state = SessionState(focus: "Task", detail: "ctx", mode: "stopwatch", elapsed: 20, noteID: "n1")
        state.interruptions = 1
        let record = TimerEngine.reset(&state, now: 1_000)
        #expect(record?.seconds == 20)
        #expect(record?.focus == "Task")
        #expect(record?.target == nil)
        #expect(state.focus.isEmpty && state.detail.isEmpty)
        #expect(state.elapsed == 0 && state.interruptions == 0 && state.noteID == nil)
    }

    @Test("Reset skips an empty or already completed session")
    func resetSkips() {
        var short = SessionState(mode: "stopwatch")
        short.runningSince = 100
        #expect(TimerEngine.reset(&short, now: 100.4) == nil)

        var completed = SessionState(mode: "timer", target: 60, elapsed: 60)
        completed.completedAt = 50
        #expect(TimerEngine.reset(&completed, now: 60) == nil)
        #expect(completed.completedAt == nil)
    }

    @Test("Switching mode archives only 60 seconds or more")
    func modeSwitch() {
        var state = SessionState(focus: "A", mode: "stopwatch", elapsed: 0)
        state.runningSince = 100
        #expect(TimerEngine.setMode(&state, to: .timer, now: 120) == nil) // 20 s: not archived
        #expect(state.isTimerMode && state.elapsed == 0 && state.runningSince == nil)

        var long = SessionState(focus: "B", mode: "timer", target: 300)
        long.runningSince = 100
        let record = TimerEngine.setMode(&long, to: .stopwatch, now: 500) // 400 s archived
        #expect(record?.seconds == 400)
        #expect(record?.mode == "timer")
        #expect(record?.target == 300)
        #expect(!long.isTimerMode && long.elapsed == 0)
        // Same mode does nothing.
        #expect(TimerEngine.setMode(&long, to: .stopwatch, now: 600) == nil)
    }

    @Test("Choosing a preset resets a paused timer, keeps a running one")
    func preset() {
        var paused = SessionState(mode: "timer", target: 1_500, elapsed: 300)
        TimerEngine.setPreset(&paused, minutes: 50)
        #expect(paused.target == 3_000)
        #expect(paused.elapsed == 0)

        var running = SessionState(mode: "timer", target: 1_500, elapsed: 300)
        running.runningSince = 1_000
        TimerEngine.setPreset(&running, minutes: 15)
        #expect(running.target == 900)
        #expect(running.elapsed == 300)
        #expect(running.runningSince == 1_000)
    }

    @Test("Interruptions increment")
    func interruptions() {
        var state = SessionState()
        #expect(TimerEngine.logInterruption(&state) == 1)
        #expect(TimerEngine.logInterruption(&state) == 2)
        #expect(state.interruptions == 2)
    }

    @Test("Live session exists only while today and unfinished")
    func liveSession() {
        var state = SessionState(focus: "Task", mode: "stopwatch")
        #expect(TimerEngine.liveSession(state, now: 1_000) == nil) // nothing yet
        state.runningSince = 1_000
        let live = TimerEngine.liveSession(state, now: 1_030)
        #expect(live?.seconds == 30)
        #expect(live?.isRunning == true)
        TimerEngine.pause(&state, now: 1_030)
        let paused = TimerEngine.liveSession(state, now: 2_000)
        #expect(paused?.isRunning == false)
        #expect(paused?.seconds == 30)
        state.completedAt = 2_000
        #expect(TimerEngine.liveSession(state, now: 2_001) == nil)
    }

    @Test("Preset lookup picks the nearest listed minutes")
    func presets() {
        #expect(Presets.nearestMinutes(to: 25 * 60) == 25)
        #expect(Presets.nearestMinutes(to: 28 * 60) == 25)
        #expect(Presets.nearestMinutes(to: 45 * 60) == 50)
        #expect(Presets.nearestMinutes(to: 120 * 60) == 90)
    }
}

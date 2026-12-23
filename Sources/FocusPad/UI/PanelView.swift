import FocusPadKit
import SwiftUI

/// The floating focus panel: a slim header and transport rail (clock, mode, preset, start),
/// then the page — serif Task title, Context editor, optional Format Bar, and quiet footer.
struct PanelView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 0) {
            PanelHeader()
            Spacer().frame(height: Space.sm)
            TransportRail()
            Spacer().frame(height: Space.md)
            Hairline()
            Spacer().frame(height: Space.md)
            taskField
            Spacer().frame(height: Space.xs)
            contextArea
            if model.isFormatBarVisible {
                FormatBar()
                    .padding(.top, Space.sm)
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
            Spacer(minLength: Space.sm)
            PanelFooter()
        }
        .padding(.horizontal, Layout.margin)
        .padding(.top, Space.lg)
        .padding(.bottom, Space.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(panelBackground)
        // The progress edge rides the very top of the panel: a vermilion fill that grows
        // with the Timer, or sweeps each minute for the Stopwatch. No room taken from content.
        .overlay(alignment: .top) { ProgressEdge() }
        .overlay(alignment: .bottomTrailing) {
            WindowResizeGrip(isEnabled: model.drawer == nil)
                .frame(width: 24, height: 24)
                .padding(Space.xs)
        }
        .gridArea("panel", inset: Space.sm)
        .animation(reduceMotion ? nil : Motion.quick, value: model.isFormatBarVisible)
    }

    private var taskField: some View {
        @Bindable var model = model
        return TextField(
            "Task", text: $model.focusText,
            prompt: Text("What are you working on?").foregroundStyle(Palette.textTertiary)
        )
        .textFieldStyle(.plain)
        .font(.taskTitle)
        .foregroundStyle(Palette.textPrimary)
        .lineLimit(1)
        .labelsHidden()
        .accessibilityLabel("Task")
        .gridProbe("task", area: "panel", edge: "task")
    }

    private var contextArea: some View {
        ZStack(alignment: .topLeading) {
            ContextEditor(
                text: model.state.detail,
                placeholder: "What matters right now?",
                bridge: model.editor,
                onChange: { model.setDetail($0) })
            if model.state.detail.isEmpty {
                Text("What matters right now? Try - for a bullet, [ ] for a checkbox.")
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.textTertiary)
                    .padding(.top, Space.xs)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .layoutPriority(1)
    }

    private var panelBackground: some View {
        // The background is the window's drag surface: SwiftUI gestures move the window, since
        // AppKit's background dragging does not reach through NSHostingView.
        LinearGradient(colors: [Palette.panelTop, Palette.panel], startPoint: .top, endPoint: .bottom)
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
    }
}

// MARK: - Header

struct PanelHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: Space.xs) {
            LiveDot()
            Text("FOCUS")
                .font(.wordmark)
                .tracking(2.2)
                .foregroundStyle(Palette.textSecondary)
                .padding(.leading, Space.xs)
                .allowsHitTesting(false)
            Spacer(minLength: Space.sm)
            IconButton(symbol: "arrow.counterclockwise", help: "Reset Session (⌘R)") {
                model.resetSession()
            }
            IconButton(symbol: "xmark", help: "Hide Panel (Esc)") {
                model.hidePanel()
            }
        }
        .frame(height: 24)
        .gridProbe("header", area: "panel", edge: "header")
    }
}

/// The status mark beside FOCUS: a breathing vermilion dot when time is flowing,
/// a check when done, a pause glyph when paused, a quiet ring when resting.
struct LiveDot: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isPaused: Bool { !model.isRunning && !model.isDone && model.state.elapsed >= 1 }

    var body: some View {
        ZStack {
            if model.isRunning {
                if reduceMotion {
                    Circle().fill(Palette.accent).frame(width: 8, height: 8)
                } else {
                    Circle()
                        .fill(Palette.accent.opacity(0.5))
                        .frame(width: 8, height: 8)
                        .phaseAnimator([false, true]) { view, expanded in
                            view.scaleEffect(expanded ? 2.1 : 1).opacity(expanded ? 0 : 0.7)
                        } animation: { _ in Motion.pulseOne }
                }
                Circle().fill(Palette.accent).frame(width: 8, height: 8)
            } else if model.isDone {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.accentText)
            } else if isPaused {
                Image(systemName: "pause.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Palette.textTertiary)
            } else {
                Circle()
                    .strokeBorder(Palette.textTertiary, lineWidth: 1)
                    .frame(width: 8, height: 8)
            }
        }
        .frame(width: 12, height: 12)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Transport rail

/// One slim row: clock, Stopwatch/Timer toggle, Preset chip (Timer only), Start/Pause.
struct TransportRail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Space.xs) {
            ClockDisplay()
            Spacer(minLength: Space.xs)
            ModeToggle()
            if model.isTimerMode {
                PresetChip()
                    .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .trailing)))
            }
            StartPauseButton()
        }
        .frame(height: Layout.startButton)
        .animation(Motion.animation(Motion.quick, reduceMotion: reduceMotion), value: model.isTimerMode)
        .gridProbe("rail", area: "panel", edge: "rail")
    }
}

/// The instrument readout. Reads `model.now`, so only this text redraws on each tick.
/// Vermilion while time is flowing or done; ink while resting or paused.
struct ClockDisplay: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let text = ClockFormat.clock(model.displayTime(at: model.now))
        let live = model.isRunning || model.isDone
        Text(text)
            .font(.focusClock)
            .monospacedDigit()
            .foregroundStyle(live ? Palette.accentText : Palette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .layoutPriority(1)
            .contentTransition(.numericText(countsDown: model.isTimerMode))
            .animation(Motion.animation(Motion.tick, reduceMotion: reduceMotion), value: text)
            .animation(Motion.fade(reduceMotion: reduceMotion), value: live)
            .accessibilityLabel("Clock")
            .accessibilityValue(text)
            .help(model.isTimerMode ? "Time left on the Timer" : "Time on the Stopwatch")
    }
}

/// Two icon segments in a small capsule: stopwatch or timer. Tooltips carry the names.
struct ModeToggle: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            segment(.stopwatch, title: "Stopwatch", symbol: "stopwatch")
            segment(.timer, title: "Timer", symbol: "timer")
        }
        .padding(2)
        .background(Capsule(style: .continuous).fill(Palette.track))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mode")
    }

    private func segment(_ mode: SessionState.Mode, title: String, symbol: String) -> some View {
        let selected = model.state.mode == mode.rawValue
        return Button {
            withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
                model.setMode(mode)
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selected ? Palette.accentText : Palette.textTertiary)
                .frame(width: 28, height: 24)
                .background {
                    if selected {
                        Capsule(style: .continuous)
                            .fill(Palette.surfaceRaised)
                            .shadow(color: Palette.shadow.opacity(0.55), radius: 3, x: 0, y: 1)
                    }
                }
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .help(selected ? "\(title) Mode" : "Switch to \(title) Mode")
        .accessibilityLabel("\(title) Mode")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A small "25m" chip that opens the Preset choices (5, 15, 25, 50, 90 minutes).
struct PresetChip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let current = Presets.nearestMinutes(to: model.state.target)
        Menu {
            ForEach(Presets.minutes, id: \.self) { minutes in
                Button {
                    model.setPreset(minutes: minutes)
                } label: {
                    if minutes == current {
                        Label("\(minutes) min", systemImage: "checkmark")
                    } else {
                        Text("\(minutes) min")
                    }
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text("\(current)m")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(.horizontal, Space.sm)
            .frame(height: 28)
            .background(Capsule(style: .continuous).fill(Palette.surface))
            .overlay(Capsule(style: .continuous).strokeBorder(Palette.hairline, lineWidth: 1))
            .contentShape(Capsule(style: .continuous))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Choose a Preset")
        .accessibilityLabel("Preset")
        .accessibilityValue("\(current) minutes")
    }
}

/// Ink while resting, vermilion while time is flowing. The one saturated control on the panel.
struct StartPauseButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let symbol = model.isRunning ? "pause.fill" : (model.isDone ? "arrow.counterclockwise" : "play.fill")
        let label = model.isRunning ? "Pause (⌘⏎)" : (model.isDone ? "Start again (⌘⏎)" : "Start (⌘⏎)")
        Button {
            model.toggleTimer()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: symbol == "pause.fill" ? 11 : 13, weight: .bold))
                .foregroundStyle(model.isRunning ? Palette.onAccent : Palette.onInk)
                .padding(.leading, symbol == "play.fill" ? 2 : 0)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
        }
        .buttonStyle(StartButtonStyle(live: model.isRunning))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// The 3 pt line along the very top edge of the panel.
/// Timer: fills with elapsed progress. Stopwatch: sweeps once a minute. Hidden while resting.
struct ProgressEdge: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let now = model.now.timeIntervalSince1970
        let elapsed = TimerMath.elapsed(model.state, now: now)
        let active = model.isRunning || elapsed > 0 || model.isDone
        let sweep = elapsed.truncatingRemainder(dividingBy: 60) / 60
        let progress = model.isTimerMode
            ? TimerMath.progress(model.state, now: now)
            : (active ? sweep : 0)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Palette.track)
                    .opacity(active ? 1 : 0)
                if active {
                    Rectangle()
                        .fill(Palette.accent)
                        .frame(width: max(0, proxy.size.width * (model.isDone ? 1 : progress)))
                }
            }
        }
        .frame(height: Layout.edgeBarHeight)
        .animation(Motion.animation(Motion.tick, reduceMotion: reduceMotion), value: progress)
        .animation(Motion.animation(Motion.ui, reduceMotion: reduceMotion), value: active)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(
            model.isTimerMode
                ? "\(Int((progress * 100).rounded())) percent of the Timer"
                : "Stopwatch seconds")
    }
}

// MARK: - Footer

struct PanelFooter: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                FooterActionButton(
                    title: "Sessions", symbol: "bookmark",
                    badge: model.notes.isEmpty ? nil : "\(model.notes.count)",
                    help: "Open Sessions (⌘P)"
                ) {
                    model.toggleDrawer(.sessions)
                }
                FooterActionButton(
                    title: "Interrupt", symbol: "bolt.fill",
                    badge: model.state.interruptions > 0 ? "\(model.state.interruptions)" : nil,
                    badgeStyle: .warning,
                    symbolTint: model.state.interruptions > 0 ? Palette.warning : Palette.textSecondary,
                    help: "Log an interruption (⌘I)"
                ) {
                    withAnimation(Motion.fade(reduceMotion: reduceMotion)) {
                        model.logInterruption()
                    }
                }
                FooterActionButton(
                    title: "Insights", symbol: "chart.bar.fill",
                    help: "Open Insights (⌘H)"
                ) {
                    model.toggleDrawer(.insights)
                }
            }
            StatusRow()
        }
        .gridProbe("footer", area: "panel", edge: "footer")
    }
}

/// A quiet, borderless footer action: icon, label, and an optional count badge. Fills on hover.
struct FooterActionButton: View {
    enum BadgeStyle {
        case accent, warning
    }

    let title: String
    let symbol: String
    var badge: String?
    var badgeStyle: BadgeStyle = .accent
    var symbolTint: Color = Palette.textSecondary
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.xs) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(symbolTint)
                    .fixedSize()
                Text(title)
                    .font(.control)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let badge {
                    CountBadge(
                        text: badge,
                        tint: badgeStyle == .warning ? Palette.warning : Palette.accentText,
                        background: badgeStyle == .warning ? Palette.warningSoft : Palette.accentSoft)
                        .fixedSize()
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
        }
        .buttonStyle(QuietButtonStyle(radius: Radius.sm))
        .help(help)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
    }
}

/// The bottom line: what the clock is doing (or a brief "Saved"), the word count, and the Format Bar toggle.
struct StatusRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Space.sm) {
            Text(statusText)
                .font(.footnote)
                .foregroundStyle(statusTint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.opacity)
                .animation(Motion.fade(reduceMotion: reduceMotion), value: statusText)
                .allowsHitTesting(false)
                .accessibilityLabel("Status")
                .accessibilityValue(statusText)
            Spacer(minLength: Space.xs)
            Text("\(Humanize.wordCount(model.state.detail)) words")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Palette.textTertiary)
                .lineLimit(1)
                .fixedSize()
                .allowsHitTesting(false)
                .accessibilityLabel("Word count")
            formatToggle
        }
        .frame(height: 24)
    }

    private var statusText: String {
        if model.savedFlash { return "Saved" }
        if model.isDone { return "Done · ⌘⏎ starts again" }
        if model.isRunning {
            return model.isTimerMode ? "Counting down · ⌘R to reset" : "Counting up · ⌘R to reset"
        }
        if TimerMath.elapsed(model.state, now: model.now.timeIntervalSince1970) >= 1 {
            return "Paused · ⌘⏎ to resume"
        }
        return "Ready · ⌘⏎ to start"
    }

    private var statusTint: Color {
        model.isDone || model.savedFlash ? Palette.accentText : Palette.textSecondary
    }

    private var formatToggle: some View {
        Button {
            withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) { model.toggleFormatBar() }
        } label: {
            Text("T")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(model.isFormatBarVisible ? Palette.accentText : Palette.textSecondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
                        .fill(model.isFormatBarVisible ? Palette.accentSoft : Color.clear))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
                        .strokeBorder(model.isFormatBarVisible ? Palette.accentBorder : Color.clear, lineWidth: 1))
        }
        .buttonStyle(GhostIconButtonStyle(size: 24, radius: Radius.xs))
        .help("Format Bar (⌥⌘,)")
        .accessibilityLabel("Format Bar")
        .accessibilityValue(model.isFormatBarVisible ? "On" : "Off")
    }
}

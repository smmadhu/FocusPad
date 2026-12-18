import FocusPadKit
import SwiftUI

/// The Insights drawer: day stepper, one ledger strip of three totals, the seven-day chart,
/// the selected day's Sessions as hairline rows with a live row, and Copy Summary.
struct InsightsDrawer: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let insights = model.insights
        let buckets = Stats.lastSevenDays(model.sessions, endingOn: model.now)
        let selectedIndex = Stats.bucketIndex(for: model.insightsDay, endingOn: model.now)
        VStack(alignment: .leading, spacing: 0) {
            DrawerHeader(title: "Insights") { model.closeDrawer() }
            dayStepper(insights)
                .padding(.top, Space.md)
            statStrip(insights)
                .padding(.top, Space.md)
            WeekChart(buckets: buckets, selectedIndex: selectedIndex)
                .padding(.top, Space.md)
            SectionLabel(text: insights.listTitle)
                .padding(.top, Space.md)
                .padding(.bottom, Space.xs)

            if insights.rows.isEmpty {
                Spacer(minLength: 0)
                EmptyState(
                    symbol: "calendar",
                    title: "No Sessions on this day",
                    hint: "Start the clock, or step to another day above.")
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(insights.rows) { row in
                            InsightRow(row: row)
                        }
                    }
                    // Gutter for the overlay scroller so it never covers durations or bolts.
                    .padding(.trailing, Space.lg)
                    .padding(.bottom, Space.xs)
                }
                .scrollIndicators(.automatic)
            }

            copyButton
                .padding(.top, Space.sm)
                .gridProbe("copy", area: "drawer", edge: "drawerCopy")
        }
        .drawerBody()
        .gridArea("drawer", inset: Space.sm)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Insights")
    }

    private func dayStepper(_ insights: DayInsights) -> some View {
        let shape = Capsule(style: .continuous)
        return ZStack {
            HStack(spacing: Space.xs) {
                IconButton(symbol: "chevron.left", help: "Previous day") {
                    withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
                        model.selectPreviousDay()
                    }
                }
                Spacer(minLength: Space.xs)
                IconButton(
                    symbol: "chevron.right", help: "Next day",
                    tint: model.canGoToNextDay ? Palette.textSecondary : Palette.textTertiary.opacity(0.4)
                ) {
                    withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
                        model.selectNextDay()
                    }
                }
                .disabled(!model.canGoToNextDay)
            }
            .padding(.horizontal, Space.xs)

            Button {
                withAnimation(Motion.animation(Motion.quick, reduceMotion: reduceMotion)) {
                    model.showToday()
                }
            } label: {
                Text(insights.dateLabel)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .contentTransition(.opacity)
                    .padding(.horizontal, Space.sm)
                    .frame(height: 28)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help(insights.isToday ? "Showing today" : "Back to Today")
            .accessibilityLabel("Day")
            .accessibilityValue(insights.dateLabel)
        }
        .frame(height: 32)
        .background(shape.fill(Palette.surface))
        .overlay(shape.strokeBorder(Palette.hairline, lineWidth: 1))
        .animation(Motion.fade(reduceMotion: reduceMotion), value: insights.dateLabel)
    }

    /// One strip, three totals, hairline rules between them — a ledger, not three floating cards.
    private func statStrip(_ insights: DayInsights) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        return HStack(spacing: 0) {
            StatCell(value: insights.focusLabel, label: "Focus", tint: Palette.accentText)
            stripDivider
            StatCell(value: "\(insights.sessionCount)", label: "Sessions")
            stripDivider
            StatCell(value: "\(insights.interruptionCount)", label: "Interruptions")
        }
        .background(shape.fill(Palette.surface))
        .overlay(shape.strokeBorder(Palette.hairline, lineWidth: 1))
        .animation(Motion.fade(reduceMotion: reduceMotion), value: insights.focusLabel)
        .animation(Motion.fade(reduceMotion: reduceMotion), value: insights.sessionCount)
        .animation(Motion.fade(reduceMotion: reduceMotion), value: insights.interruptionCount)
    }

    private var stripDivider: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(width: 1, height: 32)
            .padding(.vertical, Space.xs)
    }

    private var copyButton: some View {
        Button {
            withAnimation(Motion.fade(reduceMotion: reduceMotion)) { model.copySummary() }
        } label: {
            HStack(spacing: Space.sm) {
                Image(systemName: model.copiedSummary ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11, weight: .semibold))
                Text(model.copiedSummary ? "Copied" : "Copy Summary")
                    .font(.control)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(model.copiedSummary ? Palette.accentText : Palette.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
        }
        .buttonStyle(
            SoftButtonStyle(
                radius: Radius.sm,
                tint: model.copiedSummary ? Palette.accentSoft : Palette.surface,
                border: model.copiedSummary ? Palette.accentBorder : Palette.hairlineStrong))
        .help("Copy Summary as Markdown")
        .accessibilityLabel("Copy Summary")
        .accessibilityValue(model.copiedSummary ? "Copied" : "Ready")
    }
}

/// One number in the ledger strip.
struct StatCell: View {
    let value: String
    let label: String
    var tint: Color = Palette.textPrimary

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.statValue)
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(Palette.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.sm)
        .padding(.horizontal, Space.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

/// One row of the selected day's Sessions: time, Task, interruption bolts, duration.
/// Finished rows rest on hairlines; the live row gets the vermilion tint and outline.
struct InsightRow: View {
    let row: InsightsRow
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.row, style: .continuous)
        HStack(spacing: Space.sm) {
            Text(row.timeLabel)
                .font(.system(size: 11, weight: row.isLive ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(row.isLive ? Palette.accentText : Palette.textTertiary)
                .frame(width: 44, alignment: .leading)
                .lineLimit(1)
            Text(row.title)
                .font(.rowTitle)
                .fontWeight(row.isLive ? .semibold : .medium)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Space.xs)
            if row.interruptions > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("\(row.interruptions)")
                        .font(.microSmall)
                        .monospacedDigit()
                }
                .foregroundStyle(Palette.warning)
                .accessibilityLabel("\(row.interruptions) interruptions")
            }
            Text(row.durationLabel)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(row.isLive ? Palette.accentText : Palette.textSecondary)
                .fixedSize()
        }
        .padding(.horizontal, Space.sm)
        .frame(height: 32)
        .background {
            if row.isLive { shape.fill(Palette.accentSoft) }
        }
        .background {
            shape.fill(Palette.surfaceHover).opacity(hovering && !row.isLive ? 0.7 : 0)
        }
        .overlay {
            if row.isLive { shape.strokeBorder(Palette.accentBorder, lineWidth: 1) }
        }
        .overlay(alignment: .bottom) {
            if !row.isLive {
                Rectangle()
                    .fill(Palette.hairline)
                    .frame(height: 1)
                    .padding(.leading, Space.sm)
            }
        }
        .contentShape(shape)
        .onHover { hovering = $0 }
        .animation(Motion.hover, value: hovering)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.timeLabel), \(row.title)")
        .accessibilityValue(
            "\(row.durationLabel)" + (row.interruptions > 0 ? ", \(row.interruptions) interruptions" : ""))
    }
}

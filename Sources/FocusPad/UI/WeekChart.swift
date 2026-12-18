import FocusPadKit
import SwiftUI

/// Seven bars for the last seven days: quiet ink columns, with the selected day
/// tinted vermilion and set in a soft capsule of its own.
struct WeekChart: View {
    let buckets: [DayBucket]
    let selectedIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let barArea: CGFloat = 56
    private let barWidth: CGFloat = 24

    var body: some View {
        let maxSeconds = max(buckets.map(\.seconds).max() ?? 0, 60)
        HStack(alignment: .bottom, spacing: Space.xs) {
            ForEach(Array(buckets.enumerated()), id: \.offset) { index, bucket in
                column(index: index, bucket: bucket, maxSeconds: maxSeconds)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(Motion.animation(Motion.chart, reduceMotion: reduceMotion), value: buckets)
        .animation(Motion.animation(Motion.chart, reduceMotion: reduceMotion), value: selectedIndex)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus time for the last seven days")
        .accessibilityValue(accessibilitySummary)
    }

    private func column(index: Int, bucket: DayBucket, maxSeconds: Double) -> some View {
        let selected = index == selectedIndex
        let ratio = bucket.seconds > 0 ? max(0.08, min(1, bucket.seconds / maxSeconds)) : 0
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        return VStack(spacing: Space.xs) {
            Text(bucket.seconds > 0 ? ClockFormat.duration(bucket.seconds) : " ")
                .font(.system(size: 10, weight: selected ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(selected ? Palette.accentText : Palette.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(height: 12)
            ZStack(alignment: .bottom) {
                if bucket.seconds > 0 {
                    RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: selected
                                    ? [Palette.accent, Palette.accent.opacity(0.8)]
                                    : [Palette.textTertiary.opacity(0.62), Palette.textTertiary.opacity(0.4)],
                                startPoint: .top, endPoint: .bottom))
                        .frame(width: barWidth, height: max(4, barArea * ratio))
                } else {
                    RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
                        .fill(Palette.trackBar)
                        .frame(width: barWidth, height: 4)
                }
            }
            .frame(height: barArea, alignment: .bottom)
            Text(bucket.label)
                .font(.micro)
                .fontWeight(selected ? .bold : .medium)
                .foregroundStyle(selected ? Palette.textPrimary : Palette.textTertiary)
        }
        .padding(.vertical, Space.xs)
        .frame(maxWidth: .infinity)
        .background {
            if selected {
                shape.fill(Palette.accentSoft)
                    .overlay(shape.strokeBorder(Palette.accentBorder, lineWidth: 1))
            }
        }
        .accessibilityHidden(true)
    }

    private var accessibilitySummary: String {
        buckets.map { "\($0.label) \(ClockFormat.duration($0.seconds))" }.joined(separator: ", ")
    }
}

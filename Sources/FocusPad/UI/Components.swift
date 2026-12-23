import SwiftUI

// MARK: - Button styles

/// Ghost icon button: a square that fills quietly on hover.
/// Used for Reset, Hide, Close, Delete, and the Format Bar buttons.
struct GhostIconButtonStyle: ButtonStyle {
    var size: CGFloat = Layout.iconButton
    var radius: CGFloat = Radius.sm

    func makeBody(configuration: Configuration) -> some View {
        GhostBody(configuration: configuration, size: size, radius: radius)
    }

    private struct GhostBody: View {
        let configuration: Configuration
        let size: CGFloat
        let radius: CGFloat
        @State private var hovering = false

        var body: some View {
            configuration.label
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(hovering ? Palette.surfaceHover : Color.clear))
                .opacity(configuration.isPressed ? 0.55 : 1)
                .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .onHover { hovering = $0 }
                .animation(Motion.hover, value: hovering)
        }
    }
}

/// Quiet borderless button: footer actions. A soft hover fill only; no resting box.
struct QuietButtonStyle: ButtonStyle {
    var radius: CGFloat = Radius.sm

    func makeBody(configuration: Configuration) -> some View {
        QuietBody(configuration: configuration, radius: radius)
    }

    private struct QuietBody: View {
        let configuration: Configuration
        let radius: CGFloat
        @State private var hovering = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label
                .background(shape.fill(Palette.surfaceHover).opacity(hovering ? 0.75 : 0))
                .opacity(configuration.isPressed ? 0.55 : 1)
                .contentShape(shape)
                .onHover { hovering = $0 }
                .animation(Motion.hover, value: hovering)
        }
    }
}

/// Filled soft button: New Session, Copy Summary, and other drawer actions.
/// A hairline border, an optional tint, and a hover overlay on top of the fill.
struct SoftButtonStyle: ButtonStyle {
    var radius: CGFloat = Radius.row
    /// Resting fill; nil uses the standard surface color.
    var tint: Color?
    /// Border color; nil uses the hairline color.
    var border: Color?
    /// Hover overlay strength.
    var hoverBoost: Double = 1

    func makeBody(configuration: Configuration) -> some View {
        SoftBody(configuration: configuration, radius: radius, tint: tint, border: border, hoverBoost: hoverBoost)
    }

    private struct SoftBody: View {
        let configuration: Configuration
        let radius: CGFloat
        let tint: Color?
        let border: Color?
        let hoverBoost: Double
        @State private var hovering = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            configuration.label
                .background(shape.fill(tint ?? Palette.surface))
                .background(
                    shape.fill(Palette.surfaceHover)
                        .opacity(hovering ? min(1, 0.7 * hoverBoost) : 0))
                .overlay(shape.strokeBorder(border ?? Palette.hairline, lineWidth: 1))
                .opacity(configuration.isPressed ? 0.78 : 1)
                .contentShape(shape)
                .onHover { hovering = $0 }
                .animation(Motion.hover, value: hovering)
        }
    }
}

/// The Start / Pause transport button: ink while resting, vermilion while time is flowing.
struct StartButtonStyle: ButtonStyle {
    var live = false

    func makeBody(configuration: Configuration) -> some View {
        StartBody(configuration: configuration, live: live)
    }

    private struct StartBody: View {
        let configuration: Configuration
        let live: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .frame(width: Layout.startButton, height: Layout.startButton)
                .background(Circle().fill(live ? Palette.accent : Palette.inkFill))
                .overlay(Circle().strokeBorder(Palette.hairlineStrong.opacity(0.5), lineWidth: 1))
                .shadow(color: live ? Palette.accent.opacity(0.32) : Palette.shadow.opacity(0.5), radius: 6, x: 0, y: 2)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.93 : 1)
                .contentShape(Circle())
                .animation(Motion.press, value: configuration.isPressed)
                .animation(Motion.quick, value: live)
        }
    }
}

// MARK: - Buttons and small parts

/// A borderless icon-only button with a tooltip, the panel's standard 24 pt control.
struct IconButton: View {
    let symbol: String
    var help: String
    var tint: Color = Palette.textSecondary
    var size: CGFloat = Layout.iconButton
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityLabel(help)
        }
        .buttonStyle(GhostIconButtonStyle(size: size))
        .help(help)
    }
}

/// A small capsule count shown beside a label ("6", "Active").
struct CountBadge: View {
    let text: String
    var tint: Color = Palette.accentText
    var background: Color = Palette.accentSoft

    var body: some View {
        Text(text)
            .font(.microSmall)
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, 2)
            .background(Capsule().fill(background))
    }
}

/// Uppercase tracked caption above a list or a group ("SESSIONS", "SESSIONS TODAY").
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.sectionLabel)
            .tracking(1.4)
            .foregroundStyle(Palette.textTertiary)
            .allowsHitTesting(false)
    }
}

/// A one-pixel divider using the hairline color.
struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(height: 1)
            .allowsHitTesting(false)
    }
}

/// A quiet empty state for a drawer or list: symbol, serif title, and one hint line.
struct EmptyState: View {
    let symbol: String
    let title: String
    let hint: String

    var body: some View {
        VStack(spacing: Space.sm) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(Palette.accentText)
                .padding(.bottom, Space.xs)
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.textPrimary)
            Text(hint)
                .font(.footnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.section)
        .padding(.horizontal, Space.lg)
        .allowsHitTesting(false)
    }
}

/// The top row of a drawer: serif title on the left, Close on the right.
struct DrawerHeader: View {
    let title: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: Space.sm) {
            Text(title)
                .font(.drawerTitle)
                .foregroundStyle(Palette.textPrimary)
                .allowsHitTesting(false)
            Spacer(minLength: Space.sm)
            IconButton(symbol: "xmark", help: "Close \(title)", action: close)
        }
        .frame(height: 32)
    }
}

/// Padding shared by drawer bodies.
extension View {
    func drawerBody() -> some View {
        padding(.horizontal, Layout.margin)
            .padding(.top, Space.lg)
            .padding(.bottom, Space.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

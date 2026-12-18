import AppKit
import SwiftUI

/// FocusPad's palette: "Ink & Coral" — a calm working notebook.
/// Warm neutral charcoal (dark) or warm neutral paper (light), warm ink text, and one coral-red
/// accent for time-that-is-flowing. Interruptions are marked in mustard. Every color has light,
/// dark, and Increase Contrast values. Views never hard-code hex.
enum Palette {
    static let accent = Color(
        light: 0xC8433A, dark: 0xFF6252, hcLight: 0xA6332C, hcDark: 0xFF8578)
    /// Text and symbols on an accent fill.
    static let onAccent = Color(
        light: 0xFFF8F5, dark: 0x2B0F0B, hcLight: 0xFFFFFF, hcDark: 0x1F0A07)
    /// Accent-colored text and symbols on paper or charcoal.
    static let accentText = Color(
        light: 0xAD342C, dark: 0xFF7D6F, hcLight: 0x8C2620, hcDark: 0xFFA093)
    /// Tinted accent backgrounds: active rows, badges, selected chart column.
    static let accentSoft = Color(
        light: 0xC8433A, dark: 0xFF6252, lightAlpha: 0.10, darkAlpha: 0.15,
        hcLight: 0xA6332C, hcDark: 0xFF8578, hcLightAlpha: 0.18, hcDarkAlpha: 0.24)
    /// Outline of an accent-tinted row or badge.
    static let accentBorder = Color(
        light: 0xC8433A, dark: 0xFF6252, lightAlpha: 0.34, darkAlpha: 0.44,
        hcLight: 0xA6332C, hcDark: 0xFF8578, hcLightAlpha: 0.6, hcDarkAlpha: 0.7)

    // MARK: Ink — the resting primary action (Start button, buttons on paper)

    /// The Start button when the clock is not running: ink on paper, or paper on charcoal.
    static let inkFill = Color(
        light: 0x24211E, dark: 0xF0EDE7, hcLight: 0x0F0D0B, hcDark: 0xFFFFFF)
    static let onInk = Color(
        light: 0xFAF8F4, dark: 0x1D1B19, hcLight: 0xFFFFFF, hcDark: 0x000000)

    // MARK: Paper, charcoal, and surfaces

    /// Panel background at the bottom of the gentle gradient.
    static let panel = Color(
        light: 0xF2F1EE, dark: 0x1D1B19, hcLight: 0xFFFDFA, hcDark: 0x141210)
    /// Panel background at the top of the gentle gradient.
    static let panelTop = Color(
        light: 0xF9F8F5, dark: 0x22201D, hcLight: 0xFFFFFF, hcDark: 0x1B1917)
    /// Drawer background.
    static let drawer = Color(
        light: 0xF7F6F3, dark: 0x201E1C, hcLight: 0xFFFDFA, hcDark: 0x181614)
    /// Resting fill of controls, stat strips, the format bar tray.
    static let surface = Color(
        light: 0xFCFBF9, dark: 0x2A2724, lightAlpha: 0.92, darkAlpha: 1,
        hcLight: 0xFFFFFF, hcDark: 0x322E2B)
    /// Raised: the selected segment of the Mode control.
    static let surfaceRaised = Color(
        light: 0xFFFFFF, dark: 0x36322E, hcLight: 0xFFFFFF, hcDark: 0x3F3A36)
    /// Hover overlay for any quiet button, row, or card.
    static let surfaceHover = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.06, darkAlpha: 0.07,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.13, hcDarkAlpha: 0.13)
    /// Recessed track behind the Mode control and at the top edge when the clock rests.
    static let track = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.08, darkAlpha: 0.08,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.16, hcDarkAlpha: 0.16)
    /// A chart bar with no time yet.
    static let trackBar = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.09, darkAlpha: 0.10,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.18, hcDarkAlpha: 0.18)
    /// Code span background in the Context editor.
    static let codeFill = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.07, darkAlpha: 0.10,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.14, hcDarkAlpha: 0.18)

    // MARK: Lines

    static let hairline = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.12, darkAlpha: 0.09,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.24, hcDarkAlpha: 0.22)
    /// Border around the whole window and stronger controls.
    static let hairlineStrong = Color(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.17, darkAlpha: 0.15,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.34, hcDarkAlpha: 0.30)

    // MARK: Text

    static let textPrimary = Color(
        light: 0x1F1C18, dark: 0xECE9E4, hcLight: 0x000000, hcDark: 0xFFFFFF)
    static let textSecondary = Color(
        light: 0x5A554F, dark: 0xABA59D, hcLight: 0x38342F, hcDark: 0xD2CCC4)
    static let textTertiary = Color(
        light: 0x8C867E, dark: 0x807A72, hcLight: 0x5F5952, hcDark: 0xA6A097)

    // MARK: Meaning — interruptions only (distinct from the coral of flowing time)

    static let warning = Color(
        light: 0x8F6008, dark: 0xE7B04A, hcLight: 0x6E4905, hcDark: 0xFFD27A)
    static let warningSoft = Color(
        light: 0x9A6A0B, dark: 0xE7B04A, lightAlpha: 0.13, darkAlpha: 0.15,
        hcLight: 0x6E4905, hcDark: 0xFFD27A, hcLightAlpha: 0.22, hcDarkAlpha: 0.22)

    /// Window shadow source.
    static let shadow = Color(
        light: 0x1E1A16, dark: 0x000000, lightAlpha: 0.18, darkAlpha: 0.55)
}

/// AppKit-side colors for the Context editor and the menu bar, which draw outside SwiftUI's environment.
/// `nonisolated` so AppKit views and the layout manager (nonisolated classes) can read them;
/// NSColor instances are immutable, so sharing them is safe.
nonisolated enum AppKitPalette {
    static let accent = NSColor.dynamic(light: 0xC8433A, dark: 0xFF6252, hcLight: 0xA6332C, hcDark: 0xFF8578)
    static let accentText = NSColor.dynamic(light: 0xAD342C, dark: 0xFF7D6F, hcLight: 0x8C2620, hcDark: 0xFFA093)
    static let onAccent = NSColor.dynamic(light: 0xFFF8F5, dark: 0x2B0F0B, hcLight: 0xFFFFFF, hcDark: 0x1F0A07)
    static let warning = NSColor.dynamic(light: 0x8F6008, dark: 0xE7B04A, hcLight: 0x6E4905, hcDark: 0xFFD27A)
    static let textPrimary = NSColor.dynamic(light: 0x1F1C18, dark: 0xECE9E4, hcLight: 0x000000, hcDark: 0xFFFFFF)
    static let textSecondary = NSColor.dynamic(light: 0x5A554F, dark: 0xABA59D, hcLight: 0x38342F, hcDark: 0xD2CCC4)
    static let textTertiary = NSColor.dynamic(light: 0x8C867E, dark: 0x807A72, hcLight: 0x5F5952, hcDark: 0xA6A097)
    static let codeFill = NSColor.dynamic(
        light: 0x1E1A16, dark: 0xFFF4E6, lightAlpha: 0.07, darkAlpha: 0.10,
        hcLight: 0x1E1A16, hcDark: 0xFFF4E6, hcLightAlpha: 0.14, hcDarkAlpha: 0.18)
}

// MARK: - Type roles

/// Clean system sans for titles and controls, with SF Mono reserved as the
/// instrument voice for the clock, stat numbers, and the FOCUS wordmark.
extension Font {
    /// The compact instrument clock: monospaced, tabular, calm.
    static let focusClock = Font.system(size: 32, weight: .semibold, design: .monospaced)
    /// The Task title: plain sans-serif, like a note heading.
    static let taskTitle = Font.system(size: 20, weight: .semibold)
    /// Drawer titles ("Sessions", "Insights").
    static let drawerTitle = Font.system(size: 20, weight: .bold)
    /// Big stat numbers.
    static let statValue = Font.system(size: 21, weight: .semibold, design: .monospaced)
    /// Labels on buttons and controls.
    static let control = Font.system(size: 12, weight: .medium)
    /// Section captions ("SESSIONS").
    static let sectionLabel = Font.system(size: 10.5, weight: .semibold)
    /// The small "FOCUS" wordmark, set like a label on an instrument.
    static let wordmark = Font.system(size: 10, weight: .semibold, design: .monospaced)
    /// Status line, word count, timestamps.
    static let footnote = Font.system(size: 12, weight: .regular)
    /// Session row titles in Insights.
    static let rowTitle = Font.system(size: 13, weight: .medium)
    /// Saved Session titles in the Sessions drawer.
    static let cardTitle = Font.system(size: 14, weight: .semibold)
    /// Chart labels and small numbers.
    static let micro = Font.system(size: 11, weight: .medium)
    static let microSmall = Font.system(size: 10, weight: .semibold)
}

// MARK: - Color helpers

extension Color {
    /// A color with light, dark, and high-contrast (Increase Contrast) values, plus optional alphas.
    init(
        light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1,
        hcLight: UInt32? = nil, hcDark: UInt32? = nil, hcLightAlpha: Double? = nil, hcDarkAlpha: Double? = nil
    ) {
        self.init(nsColor: NSColor.dynamic(
            light: light, dark: dark, lightAlpha: lightAlpha, darkAlpha: darkAlpha,
            hcLight: hcLight, hcDark: hcDark,
            hcLightAlpha: hcLightAlpha ?? lightAlpha, hcDarkAlpha: hcDarkAlpha ?? darkAlpha))
    }
}

extension NSColor {
    nonisolated convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: CGFloat(alpha))
    }

    /// Adapts to light / dark / Increase Contrast the same way SwiftUI's `Palette` colors do.
    /// `nonisolated`: AppKit and SwiftUI resolve dynamic colors on background queues too.
    nonisolated static func dynamic(
        light: UInt32, dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1,
        hcLight: UInt32? = nil, hcDark: UInt32? = nil, hcLightAlpha: Double? = nil, hcDarkAlpha: Double? = nil
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            switch appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua,
                                               .accessibilityHighContrastDarkAqua]) {
            case .darkAqua:
                NSColor(hex: dark, alpha: darkAlpha)
            case .accessibilityHighContrastAqua:
                NSColor(hex: hcLight ?? light, alpha: hcLightAlpha ?? lightAlpha)
            case .accessibilityHighContrastDarkAqua:
                NSColor(hex: hcDark ?? dark, alpha: hcDarkAlpha ?? darkAlpha)
            default:
                NSColor(hex: light, alpha: lightAlpha)
            }
        }
    }
}

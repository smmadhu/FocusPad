import SwiftUI

/// Every animation in FocusPad comes from here, and every helper takes the
/// Reduce Motion setting so motion can drop to a plain fade or nothing.
enum Motion {
    /// Hover fills and button presses.
    static let hover = Animation.easeOut(duration: 0.12)
    static let press = Animation.easeOut(duration: 0.1)
    /// Small state changes: a badge, a copied label, a selected segment.
    static let quick = Animation.spring(response: 0.28, dampingFraction: 0.86)
    /// Panels and drawers swapping content.
    static let ui = Animation.spring(response: 0.34, dampingFraction: 0.9)
    /// The drawer sliding out of the panel.
    static let drawer = Animation.spring(response: 0.36, dampingFraction: 0.92)
    /// Drawer open/switch: the spring normally, a short cross-fade under Reduce Motion.
    static func drawerOpen(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.08) : drawer
    }
    /// Drawer close: the quick spring normally, the same short cross-fade under Reduce Motion.
    static func drawerClose(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.08) : quick
    }
    /// The clock's progress line catching up to the latest tick.
    static let tick = Animation.linear(duration: 0.2)
    /// Chart bars and stat numbers settling after a day change.
    static let chart = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// One cycle of the live dot's breathing pulse, used with `phaseAnimator` (skipped under Reduce Motion).
    static let pulseOne = Animation.easeOut(duration: 1.4)

    static func animation(_ base: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : base
    }

    /// Reduce Motion keeps a quick cross-fade for state changes that need feedback.
    static func fade(reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.08) : quick
    }
}

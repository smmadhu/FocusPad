import SwiftUI

/// Corner radii. Inner corners are concentric: inner = outer − inset.
enum Radius {
    /// Capsules and pills use `Capsule()` instead.
    static let xs: CGFloat = 6   // key caps, tiny badges, chart bars
    static let sm: CGFloat = 8   // icon buttons, quiet actions
    static let row: CGFloat = 10 // rows, chips, format bar
    static let md: CGFloat = 12  // cards, stat strip, fields
    static let lg: CGFloat = 16  // empty-state glyph tile
    static let panel: CGFloat = 16 // the floating panel's own corner
}

/// Fixed layout measurements that more than one view needs.
/// The panel is deliberately compact: it stays on screen all day beside other windows,
/// and the clock lives in a slim transport rail so the notes get the room.
enum Layout {
    /// The Sessions and Insights drawers slide out at this width.
    static let drawerWidth: CGFloat = 380
    /// The panel opens at 340 × 420 and never goes below this size.
    static let defaultPanelSize = CGSize(width: 340, height: 420)
    static let minPanelSize = CGSize(width: 324, height: 396)
    /// A drawer needs room for its chart and a few rows; the window grows to at least this
    /// height while a drawer is open and returns to the panel's own height when it closes.
    static let drawerMinHeight: CGFloat = 536
    /// Horizontal padding inside the panel and drawers.
    static let margin: CGFloat = 20
    /// Header and drawer icons are 24 pt; the Mac's small control size.
    static let iconButton: CGFloat = 24
    /// The circular Start / Pause transport button.
    static let startButton: CGFloat = 36
    /// Gap between the edge of the panel and its resize zone (edges; the corner grip is a view).
    static let resizeEdge: CGFloat = 8
    /// Thickness of the progress edge along the top of the panel.
    static let edgeBarHeight: CGFloat = 3
    /// The menu-bar ticker shows a slice of the Task title this wide.
    static let tickerViewport: CGFloat = 150
    /// Bump when the default panel size changes, so an older saved frame is replaced once.
    static let frameVersion = 4
}

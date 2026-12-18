import AppKit
import SwiftUI

extension Notification.Name {
    /// Posted when the corner grip finishes a drag, so the controller can save the new frame.
    static let panelResizeEnded = Notification.Name("com.madhusm.focuspad.panelResizeEnded")
}

/// The draggable resize corner at the bottom-right of the panel.
/// It draws the three diagonal strokes, shows the diagonal resize cursor over its whole 24 pt
/// square (even before the panel is key), and resizes the window live while dragged.
struct WindowResizeGrip: NSViewRepresentable {
    var isEnabled: Bool = true

    func makeNSView(context: Context) -> ResizeGripNSView {
        let view = ResizeGripNSView()
        view.isEnabled = isEnabled
        return view
    }

    func updateNSView(_ view: ResizeGripNSView, context: Context) {
        if view.isEnabled != isEnabled { view.isEnabled = isEnabled }
    }
}

final class ResizeGripNSView: NSView {
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            if !isEnabled, isDragging { endDrag() }
            window?.invalidateCursorRects(for: self)
            needsDisplay = true
        }
    }

    private var startFrame: NSRect = .zero
    /// Screen coordinates (bottom-left origin). Window coordinates would feed back into the drag:
    /// the window's origin moves with the bottom edge while the corner is being dragged.
    private var startPoint: NSPoint = .zero
    private(set) var isDragging = false
    private var trackingArea: NSTrackingArea?

    private static let diagonalCursor = NSCursor.frameResize(position: .bottomRight, directions: .all)

    override var isOpaque: Bool { false }

    /// Take the first click even when the panel is not key, so the drag starts right away.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        isEnabled ? super.hitTest(point) : nil
    }

    // MARK: Cursor

    override func resetCursorRects() {
        super.resetCursorRects()
        if isEnabled {
            addCursorRect(bounds, cursor: Self.diagonalCursor)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        if isEnabled { Self.diagonalCursor.set() }
    }

    override func mouseExited(with event: NSEvent) {
        if isEnabled && !isDragging { NSCursor.arrow.set() }
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard isEnabled else { return }
        let path = NSBezierPath()
        path.lineWidth = 1.2
        path.lineCapStyle = .round
        // Three "/" strokes growing away from the bottom-right corner (unflipped coordinates).
        for step in 0..<3 {
            let reach = CGFloat(7 + step * 4)
            path.move(to: NSPoint(x: bounds.maxX - reach, y: 3))
            path.line(to: NSPoint(x: bounds.maxX - 3, y: reach))
        }
        AppKitPalette.textTertiary.withAlphaComponent(0.6).setStroke()
        path.stroke()
    }

    // MARK: Dragging

    override func mouseDown(with event: NSEvent) {
        beginDrag(atScreenPoint: NSEvent.mouseLocation)
    }

    override func mouseDragged(with event: NSEvent) {
        drag(toScreenPoint: NSEvent.mouseLocation)
    }

    override func mouseUp(with event: NSEvent) {
        endDrag()
    }

    /// Starts a corner drag from a screen point (bottom-left origin).
    func beginDrag(atScreenPoint point: NSPoint) {
        guard isEnabled, let window else { return }
        isDragging = true
        startFrame = window.frame
        startPoint = point
        Self.diagonalCursor.set()
    }

    /// Moves the bottom-right corner to follow the pointer: dragging right widens, dragging
    /// down makes the panel taller while the top edge stays put.
    func drag(toScreenPoint point: NSPoint) {
        guard isDragging, isEnabled, let window else { return }
        let dx = point.x - startPoint.x
        let dy = point.y - startPoint.y
        var frame = startFrame
        frame.size.width = max(Layout.minPanelSize.width, startFrame.width + dx)
        frame.size.height = max(Layout.minPanelSize.height, startFrame.height - dy)
        frame.origin.y = startFrame.maxY - frame.size.height
        if frame != window.frame {
            window.setFrame(frame, display: true)
        }
    }

    /// Ends the drag and asks the controller to save the panel frame.
    func endDrag() {
        guard isDragging else { return }
        isDragging = false
        NotificationCenter.default.post(name: .panelResizeEnded, object: nil)
    }
}

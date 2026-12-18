import AppKit

/// The floating borderless panel. It can become key (for typing) without activating the app,
/// stays on every Space, and resizes from any edge through its own edge zone.
final class FocusPanel: NSPanel {
    var onEscape: (() -> Void)?
    var onResizeEnd: (() -> Void)?
    /// Off while a drawer is open, so edge drags do not stretch the drawer.
    var allowsEdgeResize = true

    private struct Edges: OptionSet {
        let rawValue: Int
        static let left = Edges(rawValue: 1 << 0)
        static let right = Edges(rawValue: 1 << 1)
        static let bottom = Edges(rawValue: 1 << 2)
        static let top = Edges(rawValue: 1 << 3)
        static let horizontal: Edges = [.left, .right]
        static let vertical: Edges = [.top, .bottom]
    }

    private var resizeEdges: Edges = []
    private var resizeStartFrame: NSRect = .zero
    private var resizeStartMouse: NSPoint = .zero
    private var resizeCursorShown = false

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Esc: close the drawer first, otherwise hide the panel.
    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            if allowsEdgeResize, event.clickCount == 1 {
                let edges = edges(at: event.locationInWindow)
                if !edges.isEmpty {
                    beginResize(edges: edges)
                    return
                }
            }
        case .leftMouseDragged:
            if !resizeEdges.isEmpty {
                continueResize()
                return
            }
        case .leftMouseUp:
            if !resizeEdges.isEmpty {
                endResize()
                return
            }
        case .mouseMoved:
            if allowsEdgeResize { updateCursor(at: event.locationInWindow) }
        default:
            break
        }
        super.sendEvent(event)
    }

    // MARK: Edges

    private func edges(at point: NSPoint) -> Edges {
        let margin = Layout.resizeEdge
        let size = frame.size
        guard point.x >= 0, point.y >= 0, point.x <= size.width, point.y <= size.height else { return [] }
        var edges: Edges = []
        if point.x <= margin { edges.insert(.left) }
        if point.x >= size.width - margin { edges.insert(.right) }
        if point.y <= margin { edges.insert(.bottom) }
        if point.y >= size.height - margin { edges.insert(.top) }
        return edges
    }

    private func cursor(for edges: Edges) -> NSCursor {
        let horizontal = edges.contains(.left) || edges.contains(.right)
        let vertical = edges.contains(.top) || edges.contains(.bottom)
        switch (horizontal, vertical) {
        case (true, true):
            if edges.contains(.left) == edges.contains(.bottom) {
                // Left + bottom, or right + top: the "/" diagonal.
                return .frameResize(position: edges.contains(.left) ? .bottomLeft : .topRight, directions: .all)
            }
            // Right + bottom, or left + top: the "\" diagonal.
            return .frameResize(position: edges.contains(.right) ? .bottomRight : .topLeft, directions: .all)
        case (true, false):
            return .frameResize(position: edges.contains(.left) ? .left : .right, directions: .all)
        default:
            return .frameResize(position: edges.contains(.top) ? .top : .bottom, directions: .all)
        }
    }

    private func updateCursor(at point: NSPoint) {
        let edges = edges(at: point)
        if edges.isEmpty {
            if resizeCursorShown {
                NSCursor.arrow.set()
                resizeCursorShown = false
            }
            return
        }
        cursor(for: edges).set()
        resizeCursorShown = true
    }

    // MARK: Resize tracking

    private func beginResize(edges: Edges) {
        resizeEdges = edges
        resizeStartFrame = frame
        resizeStartMouse = NSEvent.mouseLocation
        resizeCursorShown = true
        cursor(for: edges).set()
    }

    private func continueResize() {
        let current = NSEvent.mouseLocation
        let dx = current.x - resizeStartMouse.x
        let dy = current.y - resizeStartMouse.y
        let minWidth = Layout.minPanelSize.width
        let minHeight = Layout.minPanelSize.height
        var frame = resizeStartFrame

        if resizeEdges.contains(.right) {
            frame.size.width = max(minWidth, resizeStartFrame.width + dx)
        }
        if resizeEdges.contains(.left) {
            let width = max(minWidth, resizeStartFrame.width - dx)
            frame.origin.x = resizeStartFrame.maxX - width
            frame.size.width = width
        }
        if resizeEdges.contains(.top) {
            frame.size.height = max(minHeight, resizeStartFrame.height + dy)
        }
        if resizeEdges.contains(.bottom) {
            let height = max(minHeight, resizeStartFrame.height - dy)
            frame.origin.y = resizeStartFrame.maxY - height
            frame.size.height = height
        }
        setFrame(frame, display: true)
    }

    private func endResize() {
        resizeEdges = []
        onResizeEnd?()
    }
}

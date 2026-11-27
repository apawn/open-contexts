import AppKit

/// The row reveals the action; hovering the action itself adds a compact highlight.
@MainActor
final class SidebarActionButton: NSButton {
    private var hoverTrackingArea: NSTrackingArea?
    private var pointerInside = false

    override var isHidden: Bool {
        didSet { refreshPointerState() }
    }

    override var isEnabled: Bool {
        didSet { needsDisplay = true }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(rect: .zero,
                                 options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                 owner: self)
        addTrackingArea(area)
        hoverTrackingArea = area
        refreshPointerState()
    }

    override func mouseEntered(with event: NSEvent) {
        pointerInside = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        pointerInside = false
        needsDisplay = true
    }

    private func refreshPointerState() {
        pointerInside = !isHiddenOrHasHiddenAncestor && window.map {
            bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from: nil))
        } == true
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let pressed = cell?.isHighlighted == true
        if isEnabled && (pointerInside || pressed) {
            let side = min(16, min(bounds.width, bounds.height))
            let background = NSRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2,
                                    width: side, height: side)
            NSColor.black.withAlphaComponent(pressed ? 0.24 : 0.14).setFill()
            NSBezierPath(roundedRect: background, xRadius: 5, yRadius: 5).fill()
        }
        super.draw(dirtyRect)
    }
}

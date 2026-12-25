import AppKit
import ClickCore

private let accent = NSColor.systemOrange

@MainActor
private func overlayPanel(for screen: NSScreen, view: NSView, clickThrough: Bool) -> NSPanel {
    let panel = OverlayPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
    panel.level = .screenSaver
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.ignoresMouseEvents = clickThrough
    panel.contentView = view
    panel.setFrame(screen.frame, display: true)
    return panel
}

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
private func drawPill(_ text: String, centeredAt center: NSPoint) {
    let label = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white,
    ])
    let size = label.size()
    let box = NSRect(x: center.x - size.width / 2 - 14, y: center.y - size.height / 2 - 8,
                     width: size.width + 28, height: size.height + 16)
    NSColor.black.withAlphaComponent(0.8).setFill()
    NSBezierPath(roundedRect: box, xRadius: 10, yRadius: 10).fill()
    label.draw(at: NSPoint(x: box.minX + 14, y: box.minY + 8))
}

// MARK: - Choosing a spot

/// Covers every screen and waits for one click. That click never reaches the apps underneath.
@MainActor
final class SpotPicker {
    private var panels: [NSPanel] = []

    func pick(number: Int, completion: @escaping (CGPoint?) -> Void) {
        guard panels.isEmpty else { return }
        for screen in NSScreen.screens {
            let view = PickerView(text: "Click the spot for click \(number).  Esc to cancel.") { [weak self] point in
                self?.panels.forEach { $0.close() }
                self?.panels = []
                NSCursor.arrow.set()
                completion(point)
            }
            let panel = overlayPanel(for: screen, view: view, clickThrough: false)
            panel.acceptsMouseMovedEvents = true
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(view)
            panels.append(panel)
        }
    }
}

private final class PickerView: NSView {
    private let text: String
    private let done: (CGPoint?) -> Void
    private var mouse: NSPoint?
    private var picked: CGPoint?

    init(text: String, done: @escaping (CGPoint?) -> Void) {
        self.text = text
        self.done = done
        super.init(frame: .zero)
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
                                       owner: self))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseMoved(with event: NSEvent) {
        NSCursor.crosshair.set()
        mouse = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        mouse = nil
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) { picked = event.cgEvent?.location }

    // Closing on release, not press, keeps the release from landing on the app underneath.
    override func mouseUp(with event: NSEvent) {
        if let picked { done(picked) }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { done(nil) }  // Esc
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.18).setFill()
        bounds.fill()
        if let mouse {
            accent.setFill()
            NSRect(x: 0, y: mouse.y - 0.5, width: bounds.width, height: 1).fill()
            NSRect(x: mouse.x - 0.5, y: 0, width: 1, height: bounds.height).fill()
        }
        drawPill(text, centeredAt: NSPoint(x: bounds.midX, y: bounds.maxY - 90))
    }
}

// MARK: - Showing the chosen spots

/// Briefly draws a numbered ring on every chosen spot. Clicks pass straight through it.
@MainActor
final class SpotMarkers {
    private var panels: [NSPanel] = []
    private var hideTask: Task<Void, Never>?

    func show(_ steps: [ClickStep]) {
        hide()
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let marks = steps.enumerated().compactMap { index, step in
            step.point.map { (number: index + 1, point: NSPoint(x: $0.x, y: primaryHeight - $0.y)) }
        }
        for screen in NSScreen.screens {
            let local = marks.map { ($0.number, NSPoint(x: $0.point.x - screen.frame.minX, y: $0.point.y - screen.frame.minY)) }
            let panel = overlayPanel(for: screen, view: MarkerView(marks: local), clickThrough: true)
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self?.hide() }
        }
    }

    func hide() {
        hideTask?.cancel()
        panels.forEach { $0.close() }
        panels = []
    }
}

private final class MarkerView: NSView {
    private let marks: [(Int, NSPoint)]

    init(marks: [(Int, NSPoint)]) {
        self.marks = marks
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        for (number, point) in marks {
            for (width, color) in [(CGFloat(6), NSColor.white), (3, accent)] {
                let ring = NSBezierPath(ovalIn: NSRect(x: point.x - 18, y: point.y - 18, width: 36, height: 36))
                ring.lineWidth = width
                color.setStroke()
                ring.stroke()
            }
            accent.setFill()
            NSBezierPath(ovalIn: NSRect(x: point.x - 2.5, y: point.y - 2.5, width: 5, height: 5)).fill()
            let above = point.y + 42 < bounds.maxY - 20
            drawPill("\(number)", centeredAt: NSPoint(x: point.x, y: point.y + (above ? 42 : -42)))
        }
    }
}

import AppKit

/// The goal window's icons, as strokes in a 16 pt square. Loading SF Symbols for them would take
/// more memory than the rest of the window's contents.
enum Icon {
    case close, confirm, back, forward, trash

    static let size = NSSize(width: 16, height: 16)

    private var strokes: [[(CGFloat, CGFloat)]] {
        switch self {
        case .close: [[(3.5, 3.5), (12.5, 12.5)], [(3.5, 12.5), (12.5, 3.5)]]
        case .confirm: [[(3, 7.5), (6.5, 3.5), (13, 12.5)]]
        case .back: [[(10, 12.5), (5.5, 8), (10, 3.5)]]
        case .forward: [[(6, 12.5), (10.5, 8), (6, 3.5)]]
        case .trash: [[(2.5, 12.5), (13.5, 12.5)], [(6, 12.5), (6, 14.5), (10, 14.5), (10, 12.5)],
                      [(4, 12.5), (4.6, 1.5), (11.4, 1.5), (12, 12.5)],
                      [(6.8, 9.5), (6.9, 4.5)], [(9.2, 9.5), (9.1, 4.5)]]
        }
    }

    /// Drawn in the current stroke colour.
    func draw(in box: NSRect, flipped: Bool = false) {
        let path = NSBezierPath()
        for stroke in strokes {
            let points = stroke.map { NSPoint(x: box.minX + $0.0, y: box.minY + (flipped ? 16 - $0.1 : $0.1)) }
            path.move(to: points[0])
            points.dropFirst().forEach(path.line)
        }
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    func image(_ label: String) -> NSImage {
        let image = NSImage(size: Self.size, flipped: false) { box in
            NSColor.black.setStroke()
            draw(in: box)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = label
        return image
    }
}

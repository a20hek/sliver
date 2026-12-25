import AppKit

/// The one shape in the app: a thin rounded track with a rounded fill.
/// Until it's over there's always a gap at the end, so 98% never looks like 100%.
func drawBar(in track: NSRect, filled fraction: Double, track trackColor: NSColor, fill: NSColor) {
    let radius = track.height / 2
    trackColor.setFill()
    NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()
    guard fraction > 0 else { return }
    var filled = track
    let widest = fraction < 1 ? track.width - 2 : track.width
    filled.size.width = min(max(track.height, track.width * fraction), widest)
    fill.setFill()
    NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius).fill()
}

/// What sits in the menu bar. A template image, so macOS colours it to match the bar behind it.
/// Everything is on one line, with the digits exactly where the clock's are: 13 pt, centred by height.
enum Glyph {
    static let barWidth: CGFloat = 20

    static func image(_ look: Look, text: String, fraction: Double) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        let label = NSAttributedString(string: look == .bar ? "" : text,
                                       attributes: [.font: font, .foregroundColor: NSColor.black])
        let textStart = look == .both ? barWidth + 5 : 0
        let width = look == .bar ? barWidth : textStart + ceil(label.size().width)
        let image = NSImage(size: NSSize(width: width, height: 18), flipped: false) { bounds in
            if look != .number {
                drawBar(in: NSRect(x: 0, y: bounds.midY - 2, width: barWidth, height: 4),
                        filled: fraction, track: NSColor.black.withAlphaComponent(0.28), fill: .black)
            }
            // Placed by its digits, not its line box, which leaves room for tails digits don't have.
            label.draw(at: NSPoint(x: textStart, y: bounds.midY - font.capHeight / 2 + font.descender))
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// One line of the menu: name, bar, time left. Pointing at it swaps the time left for the percent.
final class RowView: NSView {
    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)

    private let span: Span
    private let now: Date
    private let pinned: Bool

    init(_ span: Span, at now: Date, pinned: Bool) {
        self.span = span
        self.now = now
        self.pinned = pinned
        super.init(frame: NSRect(x: 0, y: 0, width: 270, height: 28))
        setAccessibilityElement(true)
        setAccessibilityRole(.menuItem)
        setAccessibilityLabel("\(span.name), \(span.percent(at: now))%, \(remaining)")
    }

    required init?(coder: NSCoder) { nil }

    private var remaining: String {
        let left = span.left(at: now, .current)
        return left == "Done" ? left : "\(left) left"
    }

    override func draw(_ dirtyRect: NSRect) {
        let pointedAt = enclosingMenuItem?.isHighlighted == true
        if pointedAt {
            NSColor.quaternaryLabelColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 8, yRadius: 8).fill()
        }

        // 16 lines the names up with macOS's own menu items.
        let content = bounds.insetBy(dx: 16, dy: 0)
        let nameWidth: CGFloat = 82, valueWidth: CGFloat = 56, gap: CGFloat = 8
        text(span.name, .labelColor, .left, x: content.minX, width: nameWidth)
        text(pointedAt ? "\(span.percent(at: now))%" : remaining, .secondaryLabelColor, .right,
             x: content.maxX - valueWidth, width: valueWidth)
        drawBar(in: NSRect(x: content.minX + nameWidth + gap, y: bounds.midY - 2,
                           width: content.width - nameWidth - valueWidth - gap * 2, height: 4),
                filled: span.fraction(at: now), track: .quaternaryLabelColor,
                fill: pinned ? .controlAccentColor : .secondaryLabelColor)
    }

    private func text(_ string: String, _ color: NSColor, _ side: NSTextAlignment, x: CGFloat, width: CGFloat) {
        let style = NSMutableParagraphStyle()
        style.alignment = side
        style.lineBreakMode = .byTruncatingTail
        let height = ceil(Self.font.ascender - Self.font.descender)
        (string as NSString).draw(
            in: NSRect(x: x, y: bounds.midY - height / 2, width: width, height: height),
            withAttributes: [.font: Self.font, .foregroundColor: color, .paragraphStyle: style])
    }

    /// Only while highlighted: a menu that opens with a willing row highlights it straight away.
    override var acceptsFirstResponder: Bool { enclosingMenuItem?.isHighlighted == true }

    /// The menu moves the highlight itself. Choosing with Return, Enter or Space is left to the row,
    /// and nothing goes on to `super`, which would hand the arrows back to the menu a second time.
    override func keyDown(with event: NSEvent) {
        if [36, 76, 49].contains(event.keyCode) { choose() }
    }

    override func mouseUp(with event: NSEvent) { choose() }

    override func accessibilityPerformPress() -> Bool {
        choose()
        return true
    }

    private func choose() {
        guard let item = enclosingMenuItem, let action = item.action else { return }
        item.menu?.cancelTracking()
        NSApp.sendAction(action, to: item.target, from: item)
    }
}

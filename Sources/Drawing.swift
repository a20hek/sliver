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
/// The digits share the clock's line, 13 pt and centred by height, with the bar in the empty space
/// underneath. Above a bar they rise by one point, which gives the two some air.
enum Glyph {
    static let barWidth: CGFloat = 29

    static func image(_ look: Look, text: String, fraction: Double) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let label = NSAttributedString(string: look == .bar ? "" : text,
                                       attributes: [.font: font, .foregroundColor: NSColor.black])
        let textWidth = ceil(label.size().width)
        let width = look == .number ? textWidth : max(textWidth, barWidth)
        // As tall as the space macOS gives a menu bar item.
        let image = NSImage(size: NSSize(width: width, height: 22), flipped: false) { bounds in
            if look != .number {
                let height: CGFloat = look == .bar ? 4 : 3
                drawBar(in: NSRect(x: (width - barWidth) / 2, y: look == .bar ? bounds.midY - height / 2 : 0.5,
                                   width: barWidth, height: height),
                        filled: fraction, track: NSColor.black.withAlphaComponent(0.28), fill: .black)
            }
            // Placed by its digits, not its line box, which leaves room for tails digits don't have.
            let baseline = bounds.midY - font.capHeight / 2 + (look == .both ? 1 : 0)
            label.draw(at: NSPoint(x: (width - textWidth) / 2, y: baseline + font.descender))
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// One line of the menu: name, bar, what's left. Pointing at it swaps what's left for the percent,
/// and gives a number goal a + that counts up without closing the menu.
final class RowView: NSView {
    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
    private static let inset: CGFloat = 16 // Lines the names up with macOS's own menu items.
    private static let plusSize: CGFloat = 18

    /// Adds one and returns the goal as it is now, or nil when the menu had to close for it.
    var onAdd: (() -> Meter?)?
    var onEdit: (() -> Void)?

    private var meter: Meter { didSet { needsDisplay = true; describe() } }
    private let now: Date
    private let pinned: Bool

    init(_ meter: Meter, at now: Date, pinned: Bool) {
        self.meter = meter
        self.now = now
        self.pinned = pinned
        super.init(frame: NSRect(x: 0, y: 0, width: 298, height: 28))
        setAccessibilityElement(true)
        setAccessibilityRole(.menuItem)
        describe()
    }

    required init?(coder: NSCoder) { nil }

    private var pointedAt: Bool { enclosingMenuItem?.isHighlighted == true }
    private var canAdd: Bool { onAdd != nil && meter.fraction(at: now) < 1 }

    private var remaining: String {
        let left = meter.left(at: now, .current)
        return left == "Done" ? left : "\(left) left"
    }

    private func describe() {
        setAccessibilityLabel("\(meter.name), \(meter.percent(at: now))%, \(remaining)")
    }

    override func draw(_ dirtyRect: NSRect) {
        if pointedAt {
            NSColor.quaternaryLabelColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 8, yRadius: 8).fill()
        }

        let content = bounds.insetBy(dx: Self.inset, dy: 0)
        let nameWidth: CGFloat = 102, valueWidth: CGFloat = 66, gap: CGFloat = 8
        text(meter.name, .labelColor, .left, x: content.minX, width: nameWidth)
        drawBar(in: NSRect(x: content.minX + nameWidth + gap, y: bounds.midY - 2,
                           width: content.width - nameWidth - valueWidth - gap * 2, height: 4),
                filled: meter.fraction(at: now), track: .quaternaryLabelColor,
                fill: pinned ? .controlAccentColor : .secondaryLabelColor)

        let plus = pointedAt && canAdd
        text(pointedAt ? "\(meter.percent(at: now))%" : remaining, .secondaryLabelColor, .right,
             x: content.maxX - valueWidth, width: valueWidth - (plus ? Self.plusSize + gap : 0))
        if plus { drawPlus(in: NSRect(x: content.maxX - Self.plusSize, y: bounds.midY - Self.plusSize / 2,
                                      width: Self.plusSize, height: Self.plusSize)) }
    }

    private func drawPlus(in box: NSRect) {
        NSColor.tertiaryLabelColor.setFill()
        NSBezierPath(ovalIn: box).fill()
        NSColor.labelColor.setFill()
        NSBezierPath(rect: NSRect(x: box.midX - 4, y: box.midY - 0.75, width: 8, height: 1.5)).fill()
        NSBezierPath(rect: NSRect(x: box.midX - 0.75, y: box.midY - 4, width: 1.5, height: 8)).fill()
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

    // MARK: Input

    /// Only while highlighted: a menu that opens with a willing row highlights it straight away.
    override var acceptsFirstResponder: Bool { pointedAt }

    /// The menu moves the highlight itself. Choosing with Return, Enter or Space is left to the row,
    /// and nothing goes on to `super`, which would hand the arrows back to the menu a second time.
    override func keyDown(with event: NSEvent) {
        if [36, 76, 49].contains(event.keyCode) { choose() }
        if ["+", "="].contains(event.charactersIgnoringModifiers) { addOne() }
    }

    override func mouseUp(with event: NSEvent) {
        let x = convert(event.locationInWindow, from: nil).x
        if canAdd, x > bounds.maxX - Self.inset - Self.plusSize - 4 { addOne() } else { choose() }
    }

    override func rightMouseUp(with event: NSEvent) { onEdit?() }

    override func accessibilityPerformPress() -> Bool {
        choose()
        return true
    }

    private func addOne() {
        if canAdd, let new = onAdd?() { meter = new }
    }

    private func choose() {
        guard let item = enclosingMenuItem, let action = item.action else { return }
        item.menu?.cancelTracking()
        NSApp.sendAction(action, to: item.target, from: item)
    }
}

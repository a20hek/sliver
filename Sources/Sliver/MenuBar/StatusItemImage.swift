import AppKit

/// What sits in the menu bar. A template image, so macOS colours it to match the bar behind it.
/// The digits share the clock's line, 13 pt and centred by height, with the bar in the empty space
/// underneath. Above a bar they rise by one point, which gives the two some air.
enum StatusItemImage {
    static let barWidth: CGFloat = 29

    /// Everything `make` draws that can change: the text, and the fill to the 2x pixel.
    struct Look: Equatable {
        let style: MenuBarStyle, text: String, fill: Int

        init(_ style: MenuBarStyle, text: String, fraction: Double) {
            self.style = style
            self.text = style == .bar ? "" : text
            fill = style == .number ? 0 : StatusItemImage.fill(style, fraction)
        }
    }

    /// The fractions where the fill grows by a 2x pixel. It only moves between its shortest, for a
    /// sliver, and its longest, just short of full.
    static func steps(_ style: MenuBarStyle) -> [Double] {
        guard style != .number else { return [] }
        return (fill(style, .leastNonzeroMagnitude) + 1...fill(style, 1.nextDown)).map { Double($0) / (barWidth * 2) }
    }

    private static func fill(_ style: MenuBarStyle, _ fraction: Double) -> Int {
        Int(ProgressBar.width(filled: fraction, of: NSSize(width: barWidth, height: barHeight(style))) * 2)
    }

    private static func barHeight(_ style: MenuBarStyle) -> CGFloat { style == .bar ? 4 : 3 }

    static func make(_ style: MenuBarStyle, text: String, fraction: Double) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let label = NSAttributedString(string: style == .bar ? "" : text,
                                       attributes: [.font: font, .foregroundColor: NSColor.black])
        let textWidth = ceil(label.size().width)
        let width = style == .number ? textWidth : max(textWidth, barWidth)
        // As tall as the space macOS gives a menu bar item.
        let image = NSImage(size: NSSize(width: width, height: 22), flipped: false) { bounds in
            if style != .number {
                let height = barHeight(style)
                ProgressBar.draw(in: NSRect(x: (width - barWidth) / 2,
                                            y: style == .bar ? bounds.midY - height / 2 : 0.5,
                                            width: barWidth, height: height),
                                 filled: fraction, track: NSColor.black.withAlphaComponent(0.28), fill: .black)
            }
            // Placed by its digits, not its line box, which leaves room for tails digits don't have.
            let baseline = bounds.midY - font.capHeight / 2 + (style == .numberAndBar ? 1 : 0)
            label.draw(at: NSPoint(x: (width - textWidth) / 2, y: baseline + font.descender))
            return true
        }
        image.isTemplate = true
        return image
    }
}

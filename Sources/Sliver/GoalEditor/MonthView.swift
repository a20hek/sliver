import AppKit

/// A month you click a day in. macOS has one, but it's half this size and can't be scaled.
///
/// It draws its days line by line. A button for each took more memory than the rest of the goal
/// window put together, and anything much taller than a line is drawn by the GPU, for 200 MB more.
final class MonthView: NSView {
    private enum Spot: Equatable {
        case back, forward, day(Int)
    }

    private static let side: CGFloat = 36, gridTop: CGFloat = 56
    /// Always six weeks, so it's the same size whatever the month.
    static let size = NSSize(width: side * 7, height: gridTop + side * 6)

    private(set) var date: Date
    private let earliest: Date
    private let calendar = Calendar.current
    private var month = Date() {
        didSet {
            redraw()
            buttons = nil
        }
    }
    private var buttons: [SpotButton]?
    private var pointedAt: Spot? { didSet { if pointedAt != oldValue { redraw() } } }

    /// `earliest` is the first day that can be picked.
    init(_ date: Date, from earliest: Date) {
        self.date = date
        self.earliest = Calendar.current.startOfDay(for: earliest)
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        addSubview(Line(NSRect(x: 0, y: 0, width: Self.size.width, height: 24)) { [unowned self] _ in drawTitle() })
        addSubview(Line(NSRect(x: 0, y: 36, width: Self.size.width, height: 16)) { [unowned self] in drawInitials(in: $0) })
        for week in 0..<6 {
            let box = NSRect(x: 0, y: Self.gridTop + CGFloat(week) * Self.side, width: Self.size.width, height: Self.side)
            addSubview(Line(box) { [unowned self] _ in drawWeek(week) })
        }
        select(date)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }

    // MARK: Days

    private func select(_ day: Date) {
        date = max(day, earliest)
        month = calendar.dateInterval(of: .month, for: date)!.start
    }

    private func turn(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month)!
    }

    /// The day in the grid's top left corner, often in the month before.
    private var firstCell: Date {
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -lead, to: month)!
    }

    private func day(_ index: Int) -> Date { calendar.date(byAdding: .day, value: index, to: firstCell)! }

    // MARK: Spots

    private func frame(of spot: Spot) -> NSRect {
        switch spot {
        case .back: NSRect(x: Self.side * 5, y: 0, width: Self.side, height: 24)
        case .forward: NSRect(x: Self.side * 6, y: 0, width: Self.side, height: 24)
        case let .day(index): NSRect(x: CGFloat(index % 7) * Self.side, y: Self.gridTop + CGFloat(index / 7) * Self.side,
                                     width: Self.side, height: Self.side)
        }
    }

    private func isEnabled(_ spot: Spot) -> Bool {
        switch spot {
        case .back: month > earliest
        case .forward: true
        case let .day(index): day(index) >= earliest
        }
    }

    private func spot(at event: NSEvent) -> Spot? {
        let point = convert(event.locationInWindow, from: nil)
        let index = Int((point.y - Self.gridTop) / Self.side) * 7 + Int(point.x / Self.side)
        let spot: Spot? = point.y >= Self.gridTop ? .day(index) : [.back, .forward].first { frame(of: $0).contains(point) }
        return bounds.contains(point) ? spot.flatMap { isEnabled($0) ? $0 : nil } : nil
    }

    private func press(_ spot: Spot) {
        switch spot {
        case .back: turn(-1)
        case .forward: turn(1)
        case let .day(index): select(day(index))
        }
    }

    // MARK: Drawing

    private static let body = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)

    private func redraw() { subviews.forEach { $0.needsDisplay = true } }

    private func drawTitle() {
        text("\(calendar.monthName(of: month)) \(calendar.component(.year, from: month))", .systemFont(ofSize: 17),
             .labelColor, at: NSPoint(x: 0, y: 2))
        for (spot, icon) in [(Spot.back, Icon.back), (.forward, .forward)] {
            (!isEnabled(spot) ? NSColor.tertiaryLabelColor : pointedAt == spot ? .labelColor : .secondaryLabelColor).setStroke()
            icon.draw(in: frame(of: spot).insetBy(dx: 10, dy: 4), flipped: true)
        }
    }

    private func drawInitials(in line: NSRect) {
        for (column, initial) in calendar.weekdayInitials.enumerated() {
            text(initial, Self.body, .secondaryLabelColor,
                 centredIn: NSRect(x: CGFloat(column) * Self.side, y: 0, width: Self.side, height: line.height))
        }
    }

    private func drawWeek(_ week: Int) {
        for column in 0..<7 {
            let spot = Spot.day(week * 7 + column), day = day(week * 7 + column)
            let box = NSRect(x: CGFloat(column) * Self.side, y: 0, width: Self.side, height: Self.side)
            let isPicked = calendar.isDate(day, inSameDayAs: date), isUsable = isEnabled(spot)
            if isPicked || pointedAt == spot {
                (isPicked ? NSColor.controlAccentColor : .quaternaryLabelColor).setFill()
                NSBezierPath(ovalIn: box.insetBy(dx: 2, dy: 2)).fill()
            }
            let isInMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
            let color: NSColor = isPicked ? .alternateSelectedControlTextColor : calendar.isDateInToday(day) ? .controlAccentColor
                : isUsable && isInMonth ? .labelColor : .tertiaryLabelColor
            text("\(calendar.component(.day, from: day))", Self.body, color, centredIn: box)
        }
    }

    private func text(_ string: String, _ font: NSFont, _ color: NSColor, at point: NSPoint) {
        (string as NSString).draw(at: point, withAttributes: [.font: font, .foregroundColor: color])
    }

    private func text(_ string: String, _ font: NSFont, _ color: NSColor, centredIn box: NSRect) {
        let size = (string as NSString).size(withAttributes: [.font: font])
        text(string, font, color, at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
    }

    // MARK: Mouse and keyboard

    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func mouseMoved(with event: NSEvent) { pointedAt = spot(at: event) }
    override func mouseExited(with event: NSEvent) { pointedAt = nil }
    override func mouseDown(with event: NSEvent) { if let spot = spot(at: event) { press(spot) } }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        let steps: [UInt16: Int] = [123: -1, 124: 1, 125: 7, 126: -7]
        guard let days = steps[event.keyCode] else { return super.keyDown(with: event) }
        select(calendar.date(byAdding: .day, value: days, to: date)!)
    }

    // MARK: VoiceOver

    override func isAccessibilityElement() -> Bool { false }

    /// Kept until the month or the day changes: they're asked for over and over.
    override func accessibilityChildren() -> [Any]? {
        if let buttons { return buttons }
        let buttons = ([.back, .forward] + (0..<42).map(Spot.day)).map { spot in
            let button = SpotButton()
            button.press = { [weak self] in self?.press(spot) }
            button.setAccessibilityRole(.button)
            button.setAccessibilityParent(self)
            // Measured from the bottom, even in a flipped view.
            let box = frame(of: spot)
            button.setAccessibilityFrameInParentSpace(box.offsetBy(dx: 0, dy: bounds.height - box.minY - box.maxY))
            button.setAccessibilityEnabled(isEnabled(spot))
            switch spot {
            case .back: button.setAccessibilityLabel("Previous Month")
            case .forward: button.setAccessibilityLabel("Next Month")
            case let .day(index):
                let day = day(index)
                button.setAccessibilityLabel("\(calendar.weekdayName(of: day)) \(calendar.component(.day, from: day)) "
                    + "\(calendar.monthName(of: day)) \(calendar.component(.year, from: day))")
                button.setAccessibilitySelected(calendar.isDate(day, inSameDayAs: date))
            }
            return button
        }
        self.buttons = buttons
        return buttons
    }
}

private final class Line: NSView {
    private let paint: (NSRect) -> Void

    init(_ frame: NSRect, paint: @escaping (NSRect) -> Void) {
        self.paint = paint
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { paint(bounds) }
}

/// What VoiceOver finds in place of a real button.
private nonisolated final class SpotButton: NSAccessibilityElement {
    var press: (@MainActor () -> Void)?

    override func accessibilityPerformPress() -> Bool {
        MainActor.assumeIsolated { [press] in press?() }
        return true
    }
}

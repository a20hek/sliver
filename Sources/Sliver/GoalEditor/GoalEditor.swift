import AppKit

/// Name a goal, then give it a number or a date.
///
/// It hangs from the menu bar item like the menu does. NSPopover would be the usual choice, but in
/// an app that's never active it doesn't get the keyboard.
final class GoalEditor: NSObject, NSTextFieldDelegate {
    enum Outcome {
        case save(Goal), delete, cancel
    }

    // One margin, one gap, one height for every control. Text is 17 or 13, and only the name is semibold.
    private static let margin: CGFloat = 16, gap: CGFloat = 8, control: CGFloat = 36
    static let width = MonthView.size.width + margin * 2
    private static let bodyTop = margin + 24 + 12
    /// Clear space around the glass, for the shadow it casts.
    private static let shadow: CGFloat = 28

    private let goal: Goal?
    private let finish: (Outcome) -> Void
    private let panel = GlassPanel()
    private let card = FlippedView()
    private let name = NSTextField()
    private let kind = NSSegmentedControl(labels: ["Number", "Date"], trackingMode: .selectOne, target: nil, action: nil)
    private let number = FlippedView()
    private let done = NSTextField()
    private let target = NSTextField()
    private let of = NSTextField(labelWithString: "of")
    private let bar = BarView()
    /// Made when you first choose Date, since most goals are numbers.
    private var month: MonthView?
    private let confirm = NSButton()
    private var targetTyped: Bool
    private var topLeft = NSPoint.zero
    private var closed = false

    init(_ goal: Goal?, finish: @escaping (Outcome) -> Void) {
        self.goal = goal
        self.finish = finish
        targetTyped = goal != nil
        super.init()
        kind.selectedSegment = 0
        if case .date? = goal?.aim { kind.selectedSegment = 1 }
        build()
        update()
    }

    // MARK: Layout

    /// The controls, then a card hanging under them, each its own piece of glass. The controls come
    /// first so that they stay under the pointer when the calendar makes the card taller.
    private func build() {
        let inner = Self.width - Self.margin * 2
        card.frame = NSRect(x: 0, y: 0, width: Self.width, height: cardHeight)
        card.clipsToBounds = true

        plain(name, .systemFont(ofSize: 17, weight: .semibold), hint: "New Goal", label: "Name")
        name.stringValue = goal?.name ?? ""
        name.frame = NSRect(x: Self.margin - 2, y: Self.margin + 2, width: inner - (goal == nil ? 0 : 36) + 4, height: 22)

        if case let .number(so, far)? = goal?.aim {
            done.stringValue = NumberText.full(so)
            target.stringValue = NumberText.full(far)
        }

        plain(done, Self.figures, hint: "0", label: "Done")
        plain(target, Self.figures, hint: "20", label: "Target")
        of.font = .systemFont(ofSize: 17)
        of.textColor = .secondaryLabelColor
        bar.frame = NSRect(x: 0, y: 24 + 12, width: inner, height: 8)
        number.subviews = [done, of, target, bar]
        number.frame = NSRect(x: Self.margin, y: Self.bodyTop, width: inner, height: Self.numberHeight)
        card.subviews = [name, number]

        if goal != nil {
            let delete = NSButton(image: Icon.trash.image("Delete Goal"), target: self, action: #selector(deleted))
            delete.isBordered = false
            delete.contentTintColor = .secondaryLabelColor
            delete.toolTip = "Delete Goal"
            delete.frame = NSRect(x: Self.width - Self.margin - 19, y: Self.margin, width: 24, height: 24)
            card.addSubview(delete)
        }

        let root = FlippedView(frame: NSRect(origin: .zero, size: frame.size))
        let glass = Self.glass(card, radius: 26)
        glass.frame = NSRect(x: Self.shadow, y: Self.shadow + Self.control + Self.gap, width: Self.width, height: cardHeight)
        glass.autoresizingMask = .height
        root.addSubview(glass)

        kind.segmentDistribution = .fillEqually
        kind.role = .tabs
        kind.controlSize = .extraLarge
        kind.borderShape = .capsule
        kind.target = self
        kind.action = #selector(switchKind)
        let cancel = NSButton(image: Icon.close.image("Cancel"), target: self, action: #selector(cancelled))
        cancel.keyEquivalent = "\u{1b}"
        cancel.toolTip = "Cancel"
        confirm.image = Icon.confirm.image(goal == nil ? "Add" : "Save")
        confirm.toolTip = goal == nil ? "Add" : "Save"
        confirm.target = self
        confirm.action = #selector(save)
        confirm.keyEquivalent = "\r"
        for button in [cancel, confirm] {
            button.bezelStyle = .glass
            button.borderShape = .circle
            button.controlSize = .extraLarge
        }
        confirm.tintProminence = .primary
        confirm.bezelColor = .controlAccentColor
        let side = Self.control, y = Self.shadow
        cancel.frame = NSRect(x: Self.shadow, y: y, width: side, height: side)
        let tabs = Self.glass(kind, radius: side / 2)
        tabs.frame = NSRect(x: Self.shadow + side + Self.gap, y: y, width: Self.width - (side + Self.gap) * 2, height: side)
        confirm.frame = NSRect(x: Self.shadow + Self.width - side, y: y, width: side, height: side)
        for control in [cancel, tabs, confirm] {
            control.autoresizingMask = .maxYMargin
            root.addSubview(control)
        }

        let pieces = NSGlassEffectContainerView()
        pieces.contentView = root
        root.autoresizingMask = [.width, .height]
        panel.contentView = pieces
        panel.onLosingKeyboard = { [weak self] in self?.settle() }
        name.nextKeyView = target
        target.nextKeyView = done
        done.nextKeyView = name
    }

    private static func glass(_ content: NSView, radius: CGFloat) -> NSGlassEffectView {
        let glass = NSGlassEffectView()
        glass.cornerRadius = radius
        glass.contentView = content
        return glass
    }

    private func makeMonth() -> MonthView {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        let month: MonthView
        if case let .date(_, to)? = goal?.aim {
            month = MonthView(to, from: min(tomorrow, to))
        } else {
            month = MonthView(calendar.date(byAdding: .month, value: 1, to: tomorrow)!, from: tomorrow)
        }
        month.setFrameOrigin(NSPoint(x: Self.margin, y: Self.bodyTop))
        month.nextKeyView = name
        card.addSubview(month)
        return month
    }

    /// A field with no box: the text itself is the control.
    private func plain(_ field: NSTextField, _ font: NSFont, hint: String, label: String) {
        field.font = font
        field.placeholderString = hint
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setAccessibilityLabel(label)
    }

    private static let figures = NSFont.monospacedDigitSystemFont(ofSize: 17, weight: .regular)

    private var byDate: Bool { kind.selectedSegment == 1 }
    private static let numberHeight: CGFloat = 24 + 12 + 8
    private var cardHeight: CGFloat { Self.bodyTop + (byDate ? MonthView.size.height : Self.numberHeight) + Self.margin }

    private var frame: NSRect {
        let height = Self.control + Self.gap + cardHeight
        return NSRect(x: topLeft.x, y: topLeft.y - height, width: Self.width, height: height)
            .insetBy(dx: -Self.shadow, dy: -Self.shadow)
    }

    /// Grows and shrinks from the top edge, so it stays hung from the menu bar.
    private func resize() {
        guard panel.isVisible else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return panel.setFrame(frame, display: true) }
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.25
            $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            panel.animator().setFrame(frame, display: true)
        }
    }

    // MARK: Showing and closing

    func show(at topLeft: NSPoint) {
        self.topLeft = topLeft
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrame(still ? frame : frame.offsetBy(dx: 0, dy: 8), display: true)
        panel.alphaValue = 0
        focus()
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.2
            $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(frame, display: true)
        }
    }

    func focus() {
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(goal == nil ? name : byDate ? month : done)
    }

    private func close(_ outcome: Outcome) {
        guard !closed else { return }
        closed = true
        NSAnimationContext.runAnimationGroup({
            $0.duration = 0.15
            panel.animator().alphaValue = 0
        }, completionHandler: { [panel] in MainActor.assumeIsolated { panel.orderOut(nil) } })
        finish(outcome)
    }

    /// Clicking elsewhere never loses anything: a finished goal is saved, a half-typed one waits.
    private func settle() {
        if let entered { return close(entered == goal ? .cancel : .save(entered)) }
        if goal == nil, [name, done, target].allSatisfy(\.stringValue.isEmpty) { close(.cancel) }
    }

    @objc private func save() { if let entered { close(.save(entered)) } }
    @objc private func deleted() { close(.delete) }
    @objc private func cancelled() { close(.cancel) }

    // MARK: Typing

    @objc private func switchKind() {
        update()
        resize()
        panel.makeFirstResponder(name.stringValue.isEmpty ? name : byDate ? month : target)
    }

    func controlTextDidChange(_ notification: Notification) {
        let field = notification.object as? NSTextField
        if field === target { targetTyped = true }
        // "Read 20 Books" already says how many.
        if field === name, !targetTyped {
            let number = name.stringValue.components(separatedBy: " ").lazy.compactMap(NumberText.value).first
            target.stringValue = number.map(NumberText.full) ?? ""
        }
        update()
    }

    /// Return goes to whatever's still missing before it saves.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertNewline), entered == nil else { return false }
        panel.makeFirstResponder(name.stringValue.isEmpty ? name : target)
        return true
    }

    private func update() {
        number.isHidden = byDate
        if byDate, month == nil { month = makeMonth() }
        month?.isHidden = !byDate
        name.nextKeyView = byDate ? month : target
        // Laid out as a sentence, so it reads "7 of 20" however long the numbers are.
        var x: CGFloat = -2
        for field in [done, of, target] {
            let text = field.stringValue.isEmpty ? field.placeholderString! : field.stringValue
            let wide = ceil((text as NSString).size(withAttributes: [.font: field.font!]).width) + 6
            field.frame = NSRect(x: x, y: 2, width: min(wide, number.frame.width - x), height: 22)
            x = field.frame.maxX
        }
        if case let .number(so, far)? = enteredNumber { bar.fraction = min(so / far, 1) } else { bar.fraction = 0 }
        confirm.isEnabled = entered != nil
    }

    /// The goal as typed, or nil while something's missing.
    private var entered: Goal? {
        let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let aim = byDate ? enteredDate : enteredNumber else { return nil }
        return Goal(id: goal?.id ?? UUID().uuidString, name: title, aim: aim)
    }

    private var enteredNumber: Goal.Aim? {
        guard let far = NumberText.value(target.stringValue), far > 0,
              let so = done.stringValue.isEmpty ? 0 : NumberText.value(done.stringValue) else { return nil }
        return .number(done: so, of: far)
    }

    private var enteredDate: Goal.Aim? {
        guard let to = month?.date else { return nil }
        var from = Date()
        if case let .date(began, _)? = goal?.aim { from = began }
        return from < to ? .date(from: from, to: to) : nil
    }
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

private final class BarView: NSView {
    var fraction = 0.0 { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        ProgressBar.draw(in: bounds, filled: fraction, track: .quaternaryLabelColor, fill: .controlAccentColor)
    }
}

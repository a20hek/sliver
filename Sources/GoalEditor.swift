import AppKit

/// The one window in the app: name a goal, then give it a number or a date.
///
/// Like Spotlight, it takes the keyboard without making Sliver the active app, so macOS can't
/// refuse to bring it forward, and closing it puts you straight back where you were typing.
final class GoalEditor: NSObject, NSTextFieldDelegate, NSWindowDelegate {
    enum Outcome {
        case save(Goal), delete, cancel
    }

    private let goal: Goal?
    private let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private let confirm = NSButton(title: "Add", target: nil, action: #selector(save))
    private let name = NSTextField()
    private let kind = NSSegmentedControl(labels: ["Number", "Date"], trackingMode: .selectOne, target: nil, action: nil)
    private let done = NSTextField()
    private let target = NSTextField()
    private let number = NSStackView()
    private let date = NSDatePicker()
    private let format = NumberFormatter()

    init(_ goal: Goal?) {
        self.goal = goal
        super.init()
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        format.numberStyle = .decimal
        format.maximumFractionDigits = 2

        name.placeholderString = "Name"
        name.stringValue = goal?.name ?? ""
        done.placeholderString = "0"
        target.placeholderString = "20"
        date.datePickerElements = .yearMonthDay
        date.minDate = tomorrow
        date.dateValue = calendar.date(byAdding: .month, value: 1, to: tomorrow)!
        kind.selectedSegment = 0
        switch goal?.aim {
        case let .number(so, far)?:
            done.stringValue = format.string(from: so as NSNumber)!
            target.stringValue = format.string(from: far as NSNumber)!
        case let .date(_, to)?:
            kind.selectedSegment = 1
            date.minDate = min(tomorrow, to)
            date.dateValue = to
        case nil: break
        }

        for field in [name, done, target] { field.delegate = self }
        kind.segmentDistribution = .fillEqually
        kind.target = self
        kind.action = #selector(update)
        for view in [NSTextField(labelWithString: "Done"), done, NSTextField(labelWithString: "of"), target] {
            number.addArrangedSubview(view)
        }
        done.widthAnchor.constraint(equalTo: target.widthAnchor).isActive = true

        confirm.target = self
        confirm.keyEquivalent = "\r"
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(stop))
        cancel.keyEquivalent = "\u{1b}"
        let buttons = NSStackView()
        if goal != nil {
            confirm.title = "Save"
            let delete = NSButton(title: "Delete", target: self, action: #selector(remove))
            delete.hasDestructiveAction = true
            buttons.addView(delete, in: .leading)
        }
        buttons.addView(cancel, in: .trailing)
        buttons.addView(confirm, in: .trailing)

        let form = NSStackView(views: [name, kind, number, date, buttons])
        form.orientation = .vertical
        form.spacing = 12
        form.setCustomSpacing(20, after: number)
        form.setCustomSpacing(20, after: date)
        form.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 20, right: 20)
        form.alignment = .leading
        for view in form.arrangedSubviews {
            // The date's stepper hangs 7 points outside its own frame.
            view.widthAnchor.constraint(equalToConstant: view === date ? 253 : 260).isActive = true
        }
        for view in [number, date] { view.heightAnchor.constraint(equalToConstant: 26).isActive = true }

        panel.title = goal == nil ? "New Goal" : "Edit Goal"
        panel.contentView = form
        panel.delegate = self
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        if case .number? = goal?.aim { panel.initialFirstResponder = done } else { panel.initialFirstResponder = name }
        update()
    }

    func run() -> Outcome {
        panel.setContentSize(panel.contentView!.fittingSize)
        panel.center()
        NSApp.runModal(for: panel)
        panel.orderOut(nil)
        return outcome
    }

    private var outcome = Outcome.cancel

    @objc private func save() {
        guard let entered else { return }
        outcome = .save(entered)
        stop()
    }

    @objc private func remove() {
        outcome = .delete
        stop()
    }

    @objc private func stop() { NSApp.stopModal() }

    func windowWillClose(_ notification: Notification) { stop() }

    func controlTextDidChange(_ notification: Notification) { update() }

    @objc private func update() {
        number.isHidden = kind.selectedSegment == 1
        date.isHidden = !number.isHidden
        confirm.isEnabled = entered != nil
    }

    /// The goal as typed, or nil while something's missing.
    private var entered: Goal? {
        let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let aim = kind.selectedSegment == 0 ? enteredNumber : enteredDate else { return nil }
        return Goal(id: goal?.id ?? UUID().uuidString, name: title, aim: aim)
    }

    private var enteredNumber: Goal.Aim? {
        guard let far = value(target), far > 0, let so = done.stringValue.isEmpty ? 0 : value(done) else { return nil }
        return .number(done: so, of: far)
    }

    private var enteredDate: Goal.Aim? {
        let to = Calendar.current.startOfDay(for: date.dateValue)
        var from = Date()
        if case let .date(began, _)? = goal?.aim { from = began }
        return from < to ? .date(from: from, to: to) : nil
    }

    /// Reads "10,000", "$500" and "12.5 km" as numbers.
    private func value(_ field: NSTextField) -> Double? {
        format.number(from: field.stringValue.filter { $0.isNumber || String($0) == format.decimalSeparator })?.doubleValue
    }
}

import AppKit

/// The one window in the app: name a goal, then give it a number or a date.
final class GoalEditor: NSObject, NSTextFieldDelegate {
    enum Outcome {
        case save(Goal), delete, cancel
    }

    private let goal: Goal?
    private let alert = NSAlert()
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

        let width: CGFloat = 230
        for field in [name, done, target] { field.delegate = self }
        kind.segmentDistribution = .fillEqually
        kind.target = self
        kind.action = #selector(update)
        number.setViews([NSTextField(labelWithString: "Done"), done, NSTextField(labelWithString: "of"), target],
                        in: .leading)
        done.widthAnchor.constraint(equalTo: target.widthAnchor).isActive = true

        name.frame = NSRect(x: 0, y: 72, width: width, height: 24)
        kind.frame = NSRect(x: 0, y: 36, width: width, height: 24)
        number.frame = NSRect(x: 0, y: 0, width: width, height: 24)
        date.frame = number.frame
        let fields = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 96))
        fields.subviews = [name, kind, number, date]

        alert.messageText = goal == nil ? "New Goal" : "Edit Goal"
        alert.accessoryView = fields
        alert.addButton(withTitle: goal == nil ? "Add" : "Save")
        alert.addButton(withTitle: "Cancel")
        if goal != nil { alert.addButton(withTitle: "Delete").hasDestructiveAction = true }
        if case .number? = goal?.aim { alert.window.initialFirstResponder = done } else {
            alert.window.initialFirstResponder = name
        }
        update()
    }

    func run() -> Outcome {
        switch alert.runModal() {
        case .alertFirstButtonReturn: return entered.map(Outcome.save) ?? .cancel
        case .alertThirdButtonReturn: return .delete
        default: return .cancel
        }
    }

    func controlTextDidChange(_ notification: Notification) { update() }

    @objc private func update() {
        number.isHidden = kind.selectedSegment == 1
        date.isHidden = !number.isHidden
        alert.buttons[0].isEnabled = entered != nil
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

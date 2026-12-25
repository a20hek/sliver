import AppKit
import ServiceManagement

/// The menu under the menu bar item: a row for every meter, New Goal… and Options.
final class StatusMenu: NSObject, NSMenuDelegate {
    /// Named by its title, and only filled when it opens.
    private enum Submenu: String {
        case options = "Options", dayStarts = "Day Starts", dayEnds = "Day Ends", editGoal = "Edit Goal"
    }

    let menu = NSMenu()
    private(set) var hasOpened = false
    private let onChange: () -> Void
    private let onEdit: (Goal?) -> Void

    /// `onChange` runs when a setting or goal changes, `onEdit` when a goal should open, or nil for a new one.
    init(onChange: @escaping () -> Void, onEdit: @escaping (Goal?) -> Void) {
        self.onChange = onChange
        self.onEdit = onEdit
        super.init()
        menu.delegate = self
    }

    // MARK: Opening and closing

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        switch Submenu(rawValue: menu.title) {
        case nil:
            hasOpened = true
            fillMenu()
        case .options: fillOptions(menu)
        case .dayStarts: fillHours(menu, 0..<Settings.hours.upperBound, #selector(setStart), Settings.hours.lowerBound)
        case .dayEnds: fillHours(menu, Settings.hours.lowerBound + 1..<25, #selector(setEnd), Settings.hours.upperBound)
        case .editGoal: for goal in Settings.goals { add(goal.name, #selector(editGoal), to: menu, value: goal.id) }
        }
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        for row in menu.items { row.view?.needsDisplay = true }
        if let row = item?.view { row.window?.makeFirstResponder(row) }
    }

    func menuDidClose(_ menu: NSMenu) {
        // The chosen item's action still has to run, so clear up on the next turn.
        guard menu === self.menu else { return }
        DispatchQueue.main.async {
            menu.removeAllItems()
            malloc_zone_pressure_relief(nil, 0)
        }
    }

    // MARK: Items

    private func fillMenu() {
        let now = Date(), calendar = Calendar.current, hours = Settings.hours
        for unit in TimeSpan.Unit.allCases {
            addRow(TimeSpan.current(unit, at: now, hours: hours, in: calendar), at: now)
        }
        let goals = Settings.goals
        if !goals.isEmpty { menu.addItem(.separator()) }
        for goal in goals {
            let row = addRow(goal, at: now)
            if case .number = goal.aim { row.onAdd = { [weak self] in self?.addOne(to: goal.id) } }
            row.onEdit = { [weak self] in self?.closeThenEdit(goal.id) }
        }
        menu.addItem(.separator())
        add("New Goal…", #selector(newGoal), to: menu)
        add(.options, to: menu)
    }

    @discardableResult
    private func addRow(_ meter: Meter, at now: Date) -> MeterRowView {
        let row = MeterRowView(meter, at: now, pinned: meter.id == Settings.pinned)
        add(meter.name, #selector(pin), to: menu, value: meter.id).view = row
        return row
    }

    private func fillOptions(_ options: NSMenu) {
        options.addItem(.sectionHeader(title: "Menu Bar"))
        for style in MenuBarStyle.allCases {
            add(style.rawValue, #selector(setStyle), to: options, value: style.rawValue, on: style == Settings.style)
        }
        add("Show What’s Left", #selector(toggleRemaining), to: options, on: Settings.showsRemaining)
            .isEnabled = Settings.style != .bar

        options.addItem(.separator())
        add(.dayStarts, to: options)
        add(.dayEnds, to: options)
        if !Settings.goals.isEmpty { add(.editGoal, to: options) }

        options.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), to: options, on: SMAppService.mainApp.status == .enabled)
        options.addItem(withTitle: "Quit Sliver", action: #selector(NSApplication.terminate), keyEquivalent: "")
    }

    private func fillHours(_ menu: NSMenu, _ choices: Range<Int>, _ action: Selector, _ current: Int) {
        let format = DateFormatter()
        format.timeStyle = .short
        format.dateStyle = .none
        for hour in choices {
            let time = Calendar.current.date(bySettingHour: hour % 24, minute: 0, second: 0, of: Date())!
            add(hour % 24 == 0 ? "Midnight" : format.string(from: time), action, to: menu,
                value: hour, on: hour == current)
        }
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, to menu: NSMenu,
                     value: Any? = nil, on: Bool = false) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        item.state = on ? .on : .off
        return item
    }

    private func add(_ submenu: Submenu, to menu: NSMenu) {
        let filled = NSMenu(title: submenu.rawValue)
        filled.autoenablesItems = false
        filled.delegate = self
        menu.addItem(withTitle: submenu.rawValue, action: nil, keyEquivalent: "").submenu = filled
    }

    // MARK: Actions

    @objc private func pin(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Settings.pinned = id
        onChange()
    }

    @objc private func setStyle(_ sender: NSMenuItem) {
        guard let style = (sender.representedObject as? String).flatMap(MenuBarStyle.init) else { return }
        Settings.style = style
        onChange()
    }

    @objc private func toggleRemaining() {
        Settings.showsRemaining.toggle()
        onChange()
    }

    @objc private func setStart(_ sender: NSMenuItem) {
        guard let hour = sender.representedObject as? Int else { return }
        Settings.hours = hour..<Settings.hours.upperBound
        onChange()
    }

    @objc private func setEnd(_ sender: NSMenuItem) {
        guard let hour = sender.representedObject as? Int else { return }
        Settings.hours = Settings.hours.lowerBound..<hour
        onChange()
    }

    @objc private func toggleLogin() {
        let login = SMAppService.mainApp
        do {
            if login.status == .enabled { try login.unregister() } else { try login.register() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    @objc private func newGoal() { onEdit(nil) }

    @objc private func editGoal(_ sender: NSMenuItem) { edit(id: sender.representedObject as? String) }

    @objc private func edit(id: String?) { onEdit(Settings.goals.first { $0.id == id }) }

    private func closeThenEdit(_ id: String) {
        menu.cancelTracking()
        // Waits for the menu to finish closing.
        perform(#selector(edit(id:)), with: id, afterDelay: 0)
    }

    /// One at a time suits "13 books left". For bigger numbers, + opens the goal to type the new one.
    private func addOne(to id: String) -> Goal? {
        guard let index = Settings.goals.firstIndex(where: { $0.id == id }),
              case let .number(done, target) = Settings.goals[index].aim else { return nil }
        guard target <= 100 else {
            closeThenEdit(id)
            return nil
        }
        Settings.goals[index].aim = .number(done: min(done + 1, target), of: target)
        onChange()
        return Settings.goals[index]
    }
}

import AppKit
import ServiceManagement

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private var timer: DispatchSourceTimer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        item.menu = menu
        let center = NotificationCenter.default
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange,
                     NSLocale.currentLocaleDidChangeNotification] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        refresh()
    }

    // MARK: Menu bar

    /// Draws the menu bar, then sleeps until the moment it would look different.
    @objc private func refresh() {
        let now = Date()
        let spans = Span.calendarSpans(at: now, hours: Settings.hours, .current)
        let all: [Meter] = spans + Settings.goals
        let meter = all.first { $0.id == Settings.pinned } ?? spans[3]
        let text = Settings.showsWhatsLeft ? meter.left(at: now, .current) : "\(meter.percent(at: now))%"
        item.button?.image = Glyph.image(Settings.look, text: text, fraction: meter.fraction(at: now))
        item.button?.setAccessibilityLabel("\(meter.name), \(text)")

        let next = meter.nextChange(after: now, pixels: Int(Glyph.barWidth) * 2, .current)
        let wait = min(max(next.timeIntervalSince(now), 0) + 0.5, 86_400)
        timer?.cancel()
        timer = DispatchSource.makeTimerSource(queue: .main)
        timer?.schedule(wallDeadline: .now() + wait, leeway: .milliseconds(Int(min(wait * 100, 30_000))))
        timer?.setEventHandler { [weak self] in self?.refresh() }
        timer?.resume()
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        let now = Date()
        menu.removeAllItems()
        for span in Span.calendarSpans(at: now, hours: Settings.hours, .current) { addRow(span, at: now) }
        let goals = Settings.goals
        if !goals.isEmpty { menu.addItem(.separator()) }
        for goal in goals {
            let row = addRow(goal, at: now)
            if case .number = goal.aim { row.onAdd = { [weak self] in self?.addOne(to: goal.id) } }
            row.onEdit = { [weak self] in self?.closeThenEdit(goal.id) }
        }
        menu.addItem(.separator())
        add("New Goal…", #selector(newGoal), to: menu)
        submenu("Options", in: menu, options())
    }

    @discardableResult
    private func addRow(_ meter: Meter, at now: Date) -> RowView {
        let row = RowView(meter, at: now, pinned: meter.id == Settings.pinned)
        add(meter.name, #selector(pin), to: menu, value: meter.id).view = row
        return row
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        for row in menu.items { row.view?.needsDisplay = true }
        if let row = item?.view { row.window?.makeFirstResponder(row) }
    }

    func menuDidClose(_ menu: NSMenu) {
        // The chosen item's action still has to run, so clear up on the next turn.
        DispatchQueue.main.async {
            menu.removeAllItems()
            malloc_zone_pressure_relief(nil, 0)
        }
    }

    private func options() -> NSMenu {
        let options = NSMenu()
        options.autoenablesItems = false
        options.addItem(.sectionHeader(title: "Menu Bar"))
        for look in Look.allCases {
            add(look.rawValue, #selector(setLook), to: options, value: look.rawValue, on: look == Settings.look)
        }
        add("Show What’s Left", #selector(toggleWhatsLeft), to: options, on: Settings.showsWhatsLeft)
            .isEnabled = Settings.look != .bar

        options.addItem(.separator())
        let hours = Settings.hours
        submenu("Day Starts", in: options, hourMenu(0..<hours.upperBound, #selector(setStart), hours.lowerBound))
        submenu("Day Ends", in: options, hourMenu(hours.lowerBound + 1..<25, #selector(setEnd), hours.upperBound))

        let goals = Settings.goals
        if !goals.isEmpty {
            let edit = NSMenu()
            for goal in goals { add(goal.name, #selector(editGoal), to: edit, value: goal.id) }
            submenu("Edit Goal", in: options, edit)
        }

        options.addItem(.separator())
        add("Open at Login", #selector(toggleLogin), to: options, on: SMAppService.mainApp.status == .enabled)
        options.addItem(withTitle: "Quit Sliver", action: #selector(NSApplication.terminate), keyEquivalent: "")
        return options
    }

    private func hourMenu(_ choices: Range<Int>, _ action: Selector, _ current: Int) -> NSMenu {
        let hours = NSMenu()
        let format = DateFormatter()
        format.timeStyle = .short
        format.dateStyle = .none
        for hour in choices {
            let time = Calendar.current.date(bySettingHour: hour % 24, minute: 0, second: 0, of: Date())!
            add(hour % 24 == 0 ? "Midnight" : format.string(from: time), action, to: hours,
                value: hour, on: hour == current)
        }
        return hours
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

    private func submenu(_ title: String, in menu: NSMenu, _ submenu: NSMenu) {
        menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = submenu
    }

    // MARK: Actions

    @objc private func pin(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Settings.pinned = id
        refresh()
    }

    @objc private func setLook(_ sender: NSMenuItem) {
        guard let look = (sender.representedObject as? String).flatMap(Look.init) else { return }
        Settings.look = look
        refresh()
    }

    @objc private func toggleWhatsLeft() {
        Settings.showsWhatsLeft.toggle()
        refresh()
    }

    @objc private func setStart(_ sender: NSMenuItem) {
        guard let hour = sender.representedObject as? Int else { return }
        Settings.hours = hour..<Settings.hours.upperBound
        refresh()
    }

    @objc private func setEnd(_ sender: NSMenuItem) {
        guard let hour = sender.representedObject as? Int else { return }
        Settings.hours = Settings.hours.lowerBound..<hour
        refresh()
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

    // MARK: Goals

    @objc private func newGoal() { edit(nil) }

    @objc private func editGoal(_ sender: NSMenuItem) {
        edit(Settings.goals.first { $0.id == sender.representedObject as? String })
    }

    private func closeThenEdit(_ id: String) {
        menu.cancelTracking()
        // Not the main queue: it stands still for as long as a window opened from it is up.
        RunLoop.main.perform { [weak self] in self?.edit(Settings.goals.first { $0.id == id }) }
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
        refresh()
        return Settings.goals[index]
    }

    private func edit(_ goal: Goal?) {
        NSApp.activate()
        guard NSApp.modalWindow == nil else { return }
        if NSApp.mainMenu == nil { NSApp.mainMenu = Self.editMenu() }
        let outcome = GoalEditor(goal).run()
        NSApp.hide(nil) // Hands the keyboard back to the app you were in.
        switch outcome {
        case .cancel: return
        case let .save(saved):
            if let index = Settings.goals.firstIndex(where: { $0.id == saved.id }) {
                Settings.goals[index] = saved
            } else {
                Settings.goals.append(saved)
            }
        case .delete:
            Settings.goals.removeAll { $0.id == goal?.id }
            if Settings.pinned == goal?.id { Settings.pinned = "year" }
        }
        refresh()
    }

    /// Never seen, but without it ⌘V and friends do nothing in the goal window.
    private static func editMenu() -> NSMenu {
        let edit = NSMenu()
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let main = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        return main
    }
}

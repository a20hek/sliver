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
        let spans = Settings.spans(at: now)
        let span = spans.first { $0.id == Settings.pinned } ?? spans[3]
        let text = Settings.showsTimeLeft ? span.left(at: now, .current) : "\(span.percent(at: now))%"
        item.button?.image = Glyph.image(Settings.look, text: text, fraction: span.fraction(at: now))
        item.button?.setAccessibilityLabel("\(span.name), \(text)")

        let next = span.nextChange(after: now, pixels: Int(Glyph.barWidth) * 2, .current)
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
        for span in Settings.spans(at: now) {
            add(span.name, #selector(pin), to: menu, value: span.id)
                .view = RowView(span, at: now, pinned: span.id == Settings.pinned)
        }
        menu.addItem(.separator())
        submenu("Options", in: menu, options())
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
        add("Show Time Left", #selector(toggleTimeLeft), to: options, on: Settings.showsTimeLeft)
            .isEnabled = Settings.look != .bar

        options.addItem(.separator())
        let hours = Settings.hours
        submenu("Day Starts", in: options, hourMenu(0..<hours.upperBound, #selector(setStart), hours.lowerBound))
        submenu("Day Ends", in: options, hourMenu(hours.lowerBound + 1..<25, #selector(setEnd), hours.upperBound))

        options.addItem(.separator())
        add("Add Date…", #selector(addDate), to: options)
        if !Settings.dates.isEmpty {
            let remove = NSMenu()
            for date in Settings.dates { add(date.name, #selector(removeDate), to: remove, value: date.id) }
            submenu("Remove Date", in: options, remove)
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

    @objc private func toggleTimeLeft() {
        Settings.showsTimeLeft.toggle()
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

    @objc private func addDate() {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!

        let name = NSTextField(frame: NSRect(x: 0, y: 34, width: 230, height: 24))
        name.placeholderString = "Name"
        let picker = NSDatePicker(frame: NSRect(x: 0, y: 0, width: 230, height: 24))
        picker.datePickerElements = .yearMonthDay
        picker.minDate = tomorrow
        picker.dateValue = calendar.date(byAdding: .month, value: 1, to: tomorrow)!
        let fields = NSView(frame: NSRect(x: 0, y: 0, width: 230, height: 58))
        fields.subviews = [name, picker]

        let alert = NSAlert()
        alert.messageText = "Add Date"
        alert.accessoryView = fields
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = name
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let end = calendar.startOfDay(for: picker.dateValue)
        let typed = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = typed.isEmpty ? end.formatted(.dateTime.day().month(.abbreviated)) : typed
        Settings.dates.append(Span(id: UUID().uuidString, name: title, start: Date(), end: end,
                                   resets: .distantFuture))
    }

    @objc private func removeDate(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Settings.dates.removeAll { $0.id == id }
        if Settings.pinned == id { Settings.pinned = "year" }
        refresh()
    }
}

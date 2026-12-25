import AppKit

/// Keeps the menu bar item up to date, and opens the menu and the goal window under it.
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var menu: StatusMenu?
    private var timer: DispatchSourceTimer?
    private var editor: GoalEditor?
    private var shown: StatusItemImage.Look?, spoken = ""

    override init() {
        super.init()
        let menu = StatusMenu(onChange: { [unowned self] in refresh() }, onEdit: { [unowned self] in edit($0) })
        item.menu = menu.menu
        self.menu = menu
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange,
                     NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(startFresh),
                                                          name: NSWorkspace.screensDidSleepNotification, object: nil)
        refresh()
    }

    /// Opening the menu loads parts of macOS that stay in memory until an app quits. So once the
    /// screen is off, and nobody can see it, a new Sliver takes over from one that's been used.
    @objc private func startFresh() {
        guard menu?.hasOpened == true, editor == nil else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { new, _ in
            guard new != nil else { return }
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    // MARK: Menu bar

    /// Draws the menu bar item, then sleeps until the moment it would look or read different.
    @objc private func refresh() {
        let now = Date(), calendar = Calendar.current
        let meter = pinnedMeter(at: now, in: calendar), style = Settings.style, remaining = Settings.showsRemaining
        let text = remaining ? meter.remaining(at: now, in: calendar) : "\(meter.percent(at: now))%"
        let fraction = meter.fraction(at: now), look = StatusItemImage.Look(style, text: text, fraction: fraction)
        // Setting an image costs macOS about a hundred times the rest of a wake, so only a different one.
        if look != shown {
            item.button?.image = StatusItemImage.make(style, text: text, fraction: fraction)
            shown = look
        }
        let label = "\(meter.name), \(text)"
        if label != spoken {
            item.button?.setAccessibilityLabel(label)
            spoken = label
        }

        let next = meter.nextChange(after: now, remaining: remaining, steps: StatusItemImage.steps(style), in: calendar)
        let wait = min(max(next.timeIntervalSince(now), 0) + 0.5, 86_400)
        timer?.cancel()
        timer = DispatchSource.makeTimerSource(queue: .main)
        // macOS may run it up to a tenth of the wait late, to wake once for several things. No more
        // than half a second, so with the half second above, every change shows within a second.
        timer?.schedule(wallDeadline: .now() + wait, leeway: .milliseconds(Int(min(wait * 100, 500))))
        timer?.setEventHandler { [unowned self] in refresh() }
        timer?.resume()
    }

    private func pinnedMeter(at now: Date, in calendar: Calendar) -> Meter {
        let id = Settings.pinned, unit = TimeSpan.Unit(rawValue: id)
        if unit == nil, let goal = Settings.goals.first(where: { $0.id == id }) { return goal }
        return TimeSpan.current(unit ?? .year, at: now, hours: Settings.hours, in: calendar)
    }

    // MARK: Goals

    private func edit(_ goal: Goal?) {
        if let editor { return editor.focus() }
        if NSApp.mainMenu == nil { NSApp.mainMenu = Self.editMenu() }
        editor = GoalEditor(goal) { [unowned self] in finish(goal, $0) }
        editor?.show(at: cornerUnderItem(width: GoalEditor.width))
        item.button?.highlight(true)
    }

    private func finish(_ goal: Goal?, _ outcome: GoalEditor.Outcome) {
        editor = nil
        item.button?.highlight(false)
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
            if Settings.pinned == goal?.id { Settings.pinned = TimeSpan.Unit.year.rawValue }
        }
        refresh()
    }

    /// Where the menu's top left corner was, kept on the screen you clicked on.
    private func cornerUnderItem(width: CGFloat) -> NSPoint {
        let home = item.button?.window?.screen ?? NSScreen.screens[0]
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? home
        let fromRight = home.frame.maxX - (item.button?.window?.frame.minX ?? home.frame.maxX)
        return NSPoint(x: min(screen.frame.maxX - fromRight, screen.visibleFrame.maxX - width - 8),
                       y: screen.visibleFrame.maxY - 6)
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

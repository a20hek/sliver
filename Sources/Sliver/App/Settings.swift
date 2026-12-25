import Foundation

/// How the menu bar shows the pinned meter.
enum MenuBarStyle: String, CaseIterable {
    case numberAndBar = "Number and Bar"
    case bar = "Bar"
    case number = "Number"
}

/// Everything Sliver remembers.
enum Settings {
    private static var store: UserDefaults { .standard }

    /// The id of the meter in the menu bar.
    static var pinned: String {
        get { store.string(forKey: "pinned") ?? TimeSpan.Unit.year.rawValue }
        set { store.set(newValue, forKey: "pinned") }
    }

    static var style: MenuBarStyle {
        get { store.string(forKey: "look").flatMap(MenuBarStyle.init) ?? .numberAndBar }
        set { store.set(newValue.rawValue, forKey: "look") }
    }

    static var showsRemaining: Bool {
        get { store.bool(forKey: "showsWhatsLeft") }
        set { store.set(newValue, forKey: "showsWhatsLeft") }
    }

    /// The part of the day that counts.
    static var hours: Range<Int> {
        get {
            guard let saved = store.array(forKey: "hours") as? [Int], saved.count == 2,
                  saved[0] >= 0, saved[0] < saved[1], saved[1] <= 24 else { return 0..<24 }
            return saved[0]..<saved[1]
        }
        set { store.set([newValue.lowerBound, newValue.upperBound], forKey: "hours") }
    }

    static var goals: [Goal] {
        get { store.data(forKey: "goals").flatMap { try? JSONDecoder().decode([Goal].self, from: $0) } ?? [] }
        set { store.set(try? JSONEncoder().encode(newValue), forKey: "goals") }
    }
}

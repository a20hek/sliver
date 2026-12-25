import Foundation

/// How the menu bar shows the pinned span.
enum Look: String, CaseIterable {
    case both = "Number and Bar"
    case bar = "Bar"
    case number = "Number"
}

/// Everything Sliver remembers.
enum Settings {
    private static let store = UserDefaults.standard

    static var pinned: String {
        get { store.string(forKey: "pinned") ?? "year" }
        set { store.set(newValue, forKey: "pinned") }
    }

    static var look: Look {
        get { store.string(forKey: "look").flatMap(Look.init) ?? .both }
        set { store.set(newValue.rawValue, forKey: "look") }
    }

    static var showsWhatsLeft: Bool {
        get { store.bool(forKey: "showsWhatsLeft") }
        set { store.set(newValue, forKey: "showsWhatsLeft") }
    }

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

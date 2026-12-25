import Foundation

/// How the menu bar shows the pinned span.
enum Look: String, CaseIterable {
    case both = "Bar and Number"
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

    static var showsTimeLeft: Bool {
        get { store.bool(forKey: "showsTimeLeft") }
        set { store.set(newValue, forKey: "showsTimeLeft") }
    }

    static var hours: Range<Int> {
        get {
            guard let saved = store.array(forKey: "hours") as? [Int], saved.count == 2,
                  saved[0] >= 0, saved[0] < saved[1], saved[1] <= 24 else { return 0..<24 }
            return saved[0]..<saved[1]
        }
        set { store.set([newValue.lowerBound, newValue.upperBound], forKey: "hours") }
    }

    /// Dates you added. Each one fills from the moment you added it.
    static var dates: [Span] {
        get {
            (store.array(forKey: "dates") as? [[String: Any]] ?? []).compactMap { saved in
                guard let id = saved["id"] as? String, let name = saved["name"] as? String,
                      let start = saved["start"] as? Date, let end = saved["end"] as? Date,
                      start < end else { return nil }
                return Span(id: id, name: name, start: start, end: end, resets: .distantFuture)
            }
        }
        set {
            store.set(newValue.map { ["id": $0.id, "name": $0.name, "start": $0.start, "end": $0.end] },
                      forKey: "dates")
        }
    }

    static func spans(at now: Date) -> [Span] {
        Span.calendarSpans(at: now, hours: hours, .current) + dates
    }
}

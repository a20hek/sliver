import Foundation

/// Something you're working towards: a number to reach, or a date to be ready by.
struct Goal: Equatable {
    enum Aim: Equatable {
        case number(done: Double, of: Double)
        /// Fills from the moment you added it.
        case date(from: Date, to: Date)
    }

    let id: String
    var name: String
    var aim: Aim
}

extension Goal: Meter {
    func fraction(at now: Date) -> Double {
        switch aim {
        case let .number(done, target): return min(max(done / target, 0), 1)
        case let .date(from, to): return span(from, to).fraction(at: now)
        }
    }

    func remaining(at now: Date, in calendar: Calendar) -> String {
        switch aim {
        case let .number(done, target): return done < target ? NumberText.short(target - done) : "Done"
        case let .date(from, to): return span(from, to).remaining(at: now, in: calendar)
        }
    }

    func nextChange(after now: Date, remaining: Bool, steps: [Double], in calendar: Calendar) -> Date {
        switch aim {
        case .number: return .distantFuture
        case let .date(from, to): return span(from, to).nextChange(after: now, remaining: remaining, steps: steps, in: calendar)
        }
    }

    private func span(_ from: Date, _ to: Date) -> TimeSpan {
        TimeSpan(id: id, name: name, start: from, end: to, resets: .distantFuture)
    }
}

/// How a goal is kept in the settings.
extension Goal {
    init?(saved: [String: Any]) {
        guard let id = saved["id"] as? String, let name = saved["name"] as? String else { return nil }
        if let done = saved["done"] as? Double, let target = saved["target"] as? Double {
            self.init(id: id, name: name, aim: .number(done: done, of: target))
        } else if let from = saved["from"] as? Date, let to = saved["to"] as? Date {
            self.init(id: id, name: name, aim: .date(from: from, to: to))
        } else {
            return nil
        }
    }

    var saved: [String: Any] {
        switch aim {
        case let .number(done, target): return ["id": id, "name": name, "done": done, "target": target]
        case let .date(from, to): return ["id": id, "name": name, "from": from, "to": to]
        }
    }
}

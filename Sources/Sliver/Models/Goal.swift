import Foundation

/// Something you're working towards: a number to reach, or a date to be ready by.
struct Goal: Codable, Equatable {
    enum Aim: Codable, Equatable {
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
        case let .number(done, target): return done < target ? Self.short(target - done) : "Done"
        case let .date(from, to): return span(from, to).remaining(at: now, in: calendar)
        }
    }

    func nextChange(after now: Date, pixels: Int, in calendar: Calendar) -> Date {
        switch aim {
        case .number: return .distantFuture
        case let .date(from, to): return span(from, to).nextChange(after: now, pixels: pixels, in: calendar)
        }
    }

    private func span(_ from: Date, _ to: Date) -> TimeSpan {
        TimeSpan(id: id, name: name, start: from, end: to, resets: .distantFuture)
    }

    /// Short enough for a row: "2.5", "7,500", "12.5K", "3M".
    static func short(_ number: Double) -> String {
        let (scaled, unit) = number >= 1_000_000 ? (number / 1_000_000, "M")
            : number >= 10_000 ? (number / 1000, "K") : (number, "")
        let format = NumberFormatter()
        format.numberStyle = .decimal
        format.maximumFractionDigits = scaled >= 100 ? 0 : unit.isEmpty ? 2 : 1
        format.roundingMode = unit.isEmpty ? .halfUp : .down
        return format.string(from: scaled as NSNumber)! + unit
    }
}

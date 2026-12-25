import Foundation

/// A stretch of time: today, this week, or the run-up to a date.
struct TimeSpan: Meter {
    let id: String
    let name: String
    let start: Date
    let end: Date
    /// When the numbers stop being about this span and the next one takes over.
    let resets: Date

    func fraction(at now: Date) -> Double {
        min(max(now.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }

    /// The largest whole unit: "6d", then "9h", then "47m".
    func remaining(at now: Date, in calendar: Calendar) -> String {
        guard now < end else { return "Done" }
        let (count, unit) = largestUnit(at: now, in: calendar)
        switch unit {
        case .day: return "\(count)d"
        case .hour: return "\(count)h"
        default: return "\(max(count, 1))m"
        }
    }

    func nextChange(after now: Date, remaining: Bool, steps: [Double], in calendar: Calendar) -> Date {
        if now < start { return start }
        guard now < end else { return resets }
        let length = end.timeIntervalSince(start), fraction = fraction(at: now)
        var next = end
        func consider(_ moment: Date) { if moment >= now, moment < next { next = moment } }
        if remaining {
            // The last "1m" lasts until it's over.
            let (count, unit) = largestUnit(at: now, in: calendar)
            if unit != .minute || count > 1 { consider(calendar.date(byAdding: unit, value: -count, to: end) ?? end) }
        } else {
            consider(start.addingTimeInterval(((fraction * 100).rounded(.down) + 1) / 100 * length))
        }
        if let step = steps.first(where: { $0 > fraction }) { consider(start.addingTimeInterval(step * length)) }
        return next
    }

    private func largestUnit(at now: Date, in calendar: Calendar) -> (Int, Calendar.Component) {
        let parts = calendar.dateComponents([.day, .hour, .minute], from: max(now, start), to: end)
        if let days = parts.day, days > 0 { return (days, .day) }
        if let hours = parts.hour, hours > 0 { return (hours, .hour) }
        return (parts.minute ?? 0, .minute)
    }
}

extension TimeSpan {
    enum Unit: String, CaseIterable {
        case day, week, month, year
    }

    /// The day, week, month or year around `now`. `hours` is the part of the day that counts.
    static func current(_ unit: Unit, at now: Date, hours: Range<Int>, in calendar: Calendar) -> TimeSpan {
        let name: String, component: Calendar.Component
        switch unit {
        case .day: (name, component) = (calendar.weekdayName(of: now), .day)
        case .week: (name, component) = ("Week \(calendar.component(.weekOfYear, from: now))", .weekOfYear)
        case .month: (name, component) = (calendar.monthName(of: now), .month)
        case .year: (name, component) = ("\(calendar.component(.year, from: now))", .year)
        }
        let whole = calendar.dateInterval(of: component, for: now)!
        func today(_ hour: Int) -> Date? { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) }
        let opens = unit == .day && hours.lowerBound > 0 ? today(hours.lowerBound) : nil
        let closes = unit == .day && hours.upperBound < 24 ? today(hours.upperBound) : nil
        return TimeSpan(id: unit.rawValue, name: name, start: opens ?? whole.start, end: closes ?? whole.end,
                        resets: whole.end)
    }
}

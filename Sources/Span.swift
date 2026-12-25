import Foundation

/// A stretch of time that fills up: today, this week, or the run-up to a date you added.
struct Span {
    let id: String
    let name: String
    let start: Date
    let end: Date
    /// When the numbers stop being about this span and the next one takes over.
    let resets: Date

    func fraction(at now: Date) -> Double {
        min(max(now.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }

    /// Rounded down, so 100% only ever means it's over.
    func percent(at now: Date) -> Int { Int(fraction(at: now) * 100) }

    /// The largest whole unit left: "6d", then "9h", then "47m".
    func left(at now: Date, _ calendar: Calendar) -> String {
        guard now < end else { return "Done" }
        let (count, unit) = largestUnit(at: now, calendar)
        switch unit {
        case .day: return "\(count)d"
        case .hour: return "\(count)h"
        default: return "\(max(count, 1))m"
        }
    }

    /// The next moment anything drawn for this span looks different. Nothing needs to run before it.
    func nextChange(after now: Date, pixels: Int, _ calendar: Calendar) -> Date {
        if now < start { return start }
        guard now < end else { return resets }
        let length = end.timeIntervalSince(start)
        let steps = [100, pixels].map { count -> Date in
            let done = (fraction(at: now) * Double(count)).rounded(.down)
            return start.addingTimeInterval((done + 1) / Double(count) * length)
        }
        let (count, unit) = largestUnit(at: now, calendar)
        let unitEnds = calendar.date(byAdding: unit, value: -count, to: end) ?? end
        return ([end, unitEnds] + steps).filter { $0 >= now }.min() ?? end
    }

    private func largestUnit(at now: Date, _ calendar: Calendar) -> (Int, Calendar.Component) {
        let parts = calendar.dateComponents([.day, .hour, .minute], from: max(now, start), to: end)
        if let days = parts.day, days > 0 { return (days, .day) }
        if let hours = parts.hour, hours > 0 { return (hours, .hour) }
        return (parts.minute ?? 0, .minute)
    }
}

extension Span {
    /// Today, this week, this month and this year. `hours` is the part of the day that counts.
    static func calendarSpans(at now: Date, hours: Range<Int>, _ calendar: Calendar) -> [Span] {
        let format = DateFormatter()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        func name(_ pattern: String) -> String {
            format.dateFormat = pattern
            return format.string(from: now)
        }
        func span(_ id: String, _ unit: Calendar.Component, _ name: String) -> Span {
            let whole = calendar.dateInterval(of: unit, for: now)!
            return Span(id: id, name: name, start: whole.start, end: whole.end, resets: whole.end)
        }
        let whole = span("day", .day, name("EEEE"))
        let opens = calendar.date(bySettingHour: hours.lowerBound, minute: 0, second: 0, of: now)
        let closes = hours.upperBound == 24
            ? whole.end : calendar.date(bySettingHour: hours.upperBound, minute: 0, second: 0, of: now)
        let day = Span(id: "day", name: whole.name, start: opens ?? whole.start,
                       end: closes ?? whole.end, resets: whole.end)
        return [
            day,
            span("week", .weekOfYear, "Week \(calendar.component(.weekOfYear, from: now))"),
            span("month", .month, name("LLLL")),
            span("year", .year, name("yyyy")),
        ]
    }
}

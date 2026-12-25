import Foundation

var failures = 0
func expect<T: Equatable>(_ got: T, _ want: T, _ what: String) {
    if got != want { failures += 1; print("FAIL \(what): got \(got), want \(want)") }
}

func calendar(_ zone: String, firstWeekday: Int = 2) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    calendar.firstWeekday = firstWeekday
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}
func at(_ text: String, _ calendar: Calendar) -> Date {
    let format = DateFormatter()
    format.calendar = calendar
    format.timeZone = calendar.timeZone
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return format.date(from: text)!
}
func spans(_ now: Date, _ calendar: Calendar, _ hours: Range<Int> = 0..<24) -> [Span] {
    Span.calendarSpans(at: now, hours: hours, calendar)
}

let india = calendar("Asia/Kolkata")
let christmas = at("2026-12-25 14:13:00", india)
let now = spans(christmas, india)
expect(now.map(\.name), ["Friday", "Week 52", "December", "2026"], "names")
expect(now.map { $0.percent(at: christmas) }, [59, 65, 79, 98], "percents")
expect(now.map { $0.left(at: christmas, india) }, ["9h", "2d", "6d", "6d"], "time left")

// The week follows the Mac's first day of the week.
let sundays = calendar("Asia/Kolkata", firstWeekday: 1)
expect(spans(christmas, sundays)[1].left(at: christmas, sundays), "1d", "a week from Sunday")

// Never 100% before it's over; the new year starts at 0.
let eve = at("2026-12-31 23:59:59", india), newYear = at("2027-01-01 00:00:00", india)
expect(spans(eve, india)[3].percent(at: eve), 99, "last second of the year")
expect(spans(eve, india)[3].left(at: eve, india), "1m", "last second reads as a minute")
expect(spans(newYear, india)[3].percent(at: newYear), 0, "first second of the year")

// Working hours: empty before, full after, and full until midnight.
for (time, percent, left) in [("08:00", 0, "9h"), ("13:30", 50, "4h"), ("20:00", 100, "Done")] {
    let moment = at("2026-12-25 \(time):00", india)
    let day = spans(moment, india, 9..<18)[0]
    expect(day.percent(at: moment), percent, "9 to 6 at \(time)")
    expect(day.left(at: moment, india), left, "9 to 6 left at \(time)")
}
let evening = at("2026-12-25 20:00:00", india)
expect(spans(evening, india, 9..<18)[0].nextChange(after: evening, pixels: 58, india),
       at("2026-12-26 00:00:00", india), "after hours, wakes at midnight")

// A clock change must not lose a day.
let york = calendar("America/New_York")
let beforeSpring = at("2026-03-05 00:00:00", york)
let trip = Span(id: "x", name: "Trip", start: beforeSpring, end: at("2026-03-10 00:00:00", york), resets: .distantFuture)
expect(trip.left(at: beforeSpring, york), "5d", "days across a clock change")

// Goals.
func number(_ done: Double, _ target: Double) -> Goal { Goal(id: "g", name: "Books", aim: .number(done: done, of: target)) }
for (goal, percent, left) in [
    (number(0, 20), 0, "20"), (number(7, 20), 35, "13"), (number(20, 20), 100, "Done"), (number(25, 20), 100, "Done"),
    (number(29, 100), 29, "71"), (number(9.9, 10), 99, "0.1"), (number(0, 2.5), 0, "2.5"),
    (number(2_500, 10_000), 25, "7,500"), (number(0, 12_999), 0, "12.9K"), (number(1, 1_000_000), 0, "999K"),
    (number(0, 3_000_000), 0, "3M"),
] {
    expect(goal.percent(at: christmas), percent, "percent of \(goal.aim)")
    expect(goal.left(at: christmas, india), left, "left of \(goal.aim)")
}
let race = Goal(id: "r", name: "Race", aim: .date(from: at("2026-12-15 00:00:00", india), to: at("2027-01-04 00:00:00", india)))
expect(race.percent(at: at("2026-12-25 00:00:00", india)), 50, "halfway to a date")
expect(race.left(at: at("2026-12-25 00:00:00", india), india), "10d", "days to a date")
let saved = [number(7, 20), race]
expect(try! JSONDecoder().decode([Goal].self, from: JSONEncoder().encode(saved)), saved, "goals survive saving")

// Sleeping until nextChange never misses a change, and never spins.
func looks(_ span: Span, _ now: Date, _ calendar: Calendar) -> [String] {
    ["\(span.percent(at: now))", "\(Int(span.fraction(at: now) * 58))", span.left(at: now, calendar)]
}
// At most one redraw per percent, per pixel, per day, and per hour and minute of the last day.
for (index, days) in [(0, 0), (1, 7), (2, 31), (3, 365)] {
    let limit = 100 + 58 + days + 24 + 60
    var moment = at("2026-01-01 00:00:00", india), wakes = 0
    let end = spans(moment, india)[index].end
    while moment < end {
        let span = spans(moment, india)[index]
        let next = span.nextChange(after: moment, pixels: 58, india)
        let justBefore = moment.addingTimeInterval(next.timeIntervalSince(moment) - 0.01)
        if justBefore > moment { expect(looks(span, justBefore, india), looks(span, moment, india), "\(span.id) missed a change before \(next)") }
        moment = next.addingTimeInterval(0.5)
        wakes += 1
        if wakes > limit { break }
    }
    expect(wakes <= limit, true, "\(index) woke too often (\(wakes))")
    print("span \(index): \(wakes) redraws from start to end")
}

print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)

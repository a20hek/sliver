import Foundation
import Testing
@testable import Sliver

struct TimeSpanTests {
    @Test(arguments: [
        (TimeSpan.Unit.day, "Friday", 59, "9h"), (.week, "Week 52", 65, "2d"),
        (.month, "December", 79, "6d"), (.year, "2026", 98, "6d"),
    ])
    func describesNow(unit: TimeSpan.Unit, name: String, percent: Int, remaining: String) {
        let span = span(unit, at: christmas)
        #expect(span.name == name)
        #expect(span.percent(at: christmas) == percent)
        #expect(span.remaining(at: christmas, in: india) == remaining)
    }

    @Test func weekFollowsTheFirstWeekday() {
        let sundays = calendar("Asia/Kolkata", firstWeekday: 1)
        #expect(span(.week, at: christmas, in: sundays).remaining(at: christmas, in: sundays) == "1d")
        #expect(india.weekdayInitials == ["M", "T", "W", "T", "F", "S", "S"])
        #expect(sundays.weekdayInitials == ["S", "M", "T", "W", "T", "F", "S"])
    }

    /// The names are written out in the app, so check them against the system's.
    @Test func namesMatchTheSystem() {
        for days in stride(from: 0, to: 366, by: 5) {
            let date = india.date(byAdding: .day, value: days, to: christmas)!
            #expect(india.weekdayName(of: date) == india.standaloneWeekdaySymbols[india.component(.weekday, from: date) - 1])
            #expect(india.monthName(of: date) == india.standaloneMonthSymbols[india.component(.month, from: date) - 1])
        }
    }

    @Test func neverFullBeforeItsOver() {
        let eve = moment("2026-12-31 23:59:59"), newYear = moment("2027-01-01 00:00:00")
        #expect(span(.year, at: eve).percent(at: eve) == 99)
        #expect(span(.year, at: eve).remaining(at: eve, in: india) == "1m")
        #expect(span(.year, at: newYear).percent(at: newYear) == 0)
    }

    @Test(arguments: [("08:00", 0, "9h"), ("13:30", 50, "4h"), ("20:00", 100, "Done")])
    func countsOnlyTheHoursOfTheDay(time: String, percent: Int, remaining: String) {
        let now = moment("2026-12-25 \(time):00")
        let day = span(.day, at: now, hours: 9..<18)
        #expect(day.percent(at: now) == percent)
        #expect(day.remaining(at: now, in: india) == remaining)
    }

    @Test func afterHoursItWakesAtMidnight() {
        let evening = moment("2026-12-25 20:00:00")
        #expect(span(.day, at: evening, hours: 9..<18).nextChange(after: evening, pixels: 58, in: india)
            == moment("2026-12-26 00:00:00"))
    }

    @Test func aClockChangeDoesntLoseADay() {
        let york = calendar("America/New_York")
        let start = moment("2026-03-05 00:00:00", in: york)
        let trip = TimeSpan(id: "", name: "", start: start, end: moment("2026-03-10 00:00:00", in: york), resets: .distantFuture)
        #expect(trip.remaining(at: start, in: york) == "5d")
    }

    /// Sleeping until `nextChange` never misses a change, and never wakes more than once for each
    /// percent, pixel and day, and each hour and minute of the last day.
    @Test(arguments: [(TimeSpan.Unit.day, 0), (.week, 7), (.month, 31), (.year, 365)])
    func sleepsUntilSomethingChanges(unit: TimeSpan.Unit, days: Int) {
        func looks(_ span: TimeSpan, at now: Date) -> [String] {
            ["\(span.percent(at: now))", "\(Int(span.fraction(at: now) * 58))", span.remaining(at: now, in: india)]
        }
        var now = moment("2026-01-01 00:00:00"), wakes = 0
        let end = span(unit, at: now).end
        while now < end, wakes < 1000 {
            let span = span(unit, at: now)
            let next = span.nextChange(after: now, pixels: 58, in: india)
            let justBefore = next.addingTimeInterval(-0.01)
            if justBefore > now { #expect(looks(span, at: justBefore) == looks(span, at: now)) }
            now = next.addingTimeInterval(0.5)
            wakes += 1
        }
        #expect(wakes <= 100 + 58 + days + 24 + 60)
    }
}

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
        #expect(span(.day, at: evening, hours: 9..<18).nextChange(after: evening, remaining: false, steps: [], in: india)
            == moment("2026-12-26 00:00:00"))
    }

    @Test func aClockChangeDoesntLoseADay() {
        let york = calendar("America/New_York")
        let start = moment("2026-03-05 00:00:00", in: york)
        let trip = TimeSpan(id: "", name: "", start: start, end: moment("2026-03-10 00:00:00", in: york), resets: .distantFuture)
        #expect(trip.remaining(at: start, in: york) == "5d")
    }

    /// Sleeping until `nextChange` never misses a change to the menu bar or what VoiceOver reads,
    /// and every wake changes one of them.
    @Test(arguments: [(TimeSpan.Unit.day, 0), (.week, 7), (.month, 31), (.year, 365)])
    func sleepsUntilSomethingChanges(unit: TimeSpan.Unit, days: Int) {
        for style in MenuBarStyle.allCases {
            for remaining in [false, true] {
                func text(_ span: TimeSpan, at now: Date) -> String {
                    remaining ? span.remaining(at: now, in: india) : "\(span.percent(at: now))%"
                }
                func look(_ span: TimeSpan, at now: Date) -> StatusItemImage.Look {
                    StatusItemImage.Look(style, text: text(span, at: now), fraction: span.fraction(at: now))
                }
                // Half a second in, as when the last one ends.
                var now = moment("2026-01-01 00:00:00").addingTimeInterval(0.5), wakes = 0
                let span = span(unit, at: now), steps = StatusItemImage.steps(style)
                while now < span.end, wakes < 1000 {
                    let next = span.nextChange(after: now, remaining: remaining, steps: steps, in: india)
                    let justBefore = next.addingTimeInterval(-0.01), woken = next.addingTimeInterval(0.5)
                    if justBefore > now {
                        #expect(look(span, at: justBefore) == look(span, at: now))
                        #expect(text(span, at: justBefore) == text(span, at: now))
                    }
                    #expect(look(span, at: woken) != look(span, at: now) || text(span, at: woken) != text(span, at: now))
                    now = woken
                    wakes += 1
                }
                #expect(wakes <= (remaining ? days + 24 + 60 : 100) + steps.count + 1)
            }
        }
    }
}

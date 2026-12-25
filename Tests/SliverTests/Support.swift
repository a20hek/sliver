import Foundation
@testable import Sliver

func calendar(_ zone: String, firstWeekday: Int = 2) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    calendar.firstWeekday = firstWeekday
    calendar.locale = Locale(identifier: "en_US")
    return calendar
}

let india = calendar("Asia/Kolkata")
let christmas = moment("2026-12-25 14:13:00")

func moment(_ text: String, in calendar: Calendar = india) -> Date {
    let format = DateFormatter()
    format.calendar = calendar
    format.timeZone = calendar.timeZone
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return format.date(from: text)!
}

func span(_ unit: TimeSpan.Unit, at now: Date, hours: Range<Int> = 0..<24, in calendar: Calendar = india) -> TimeSpan {
    .current(unit, at: now, hours: hours, in: calendar)
}

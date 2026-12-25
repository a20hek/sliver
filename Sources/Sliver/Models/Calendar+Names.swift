import Foundation

/// In English, like the rest of the app. Asking Foundation for these loads its language database,
/// which costs more than everything else Sliver does at launch.
extension Calendar {
    private static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    private static let months = ["January", "February", "March", "April", "May", "June", "July",
                                 "August", "September", "October", "November", "December"]

    func weekdayName(of date: Date) -> String {
        Self.weekdays[component(.weekday, from: date) - 1]
    }

    func monthName(of date: Date) -> String {
        (identifier == .gregorian ? Self.months : standaloneMonthSymbols)[component(.month, from: date) - 1]
    }

    /// One letter for each day, starting from the Mac's first day of the week.
    var weekdayInitials: [String] {
        (0..<7).map { String(Self.weekdays[($0 + firstWeekday - 1) % 7].prefix(1)) }
    }
}

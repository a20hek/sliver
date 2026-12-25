import Foundation

/// Anything that fills up: a stretch of time, or a goal.
protocol Meter {
    var id: String { get }
    var name: String { get }
    func fraction(at now: Date) -> Double
    /// How much is still to go: "6d", "13", or "Done".
    func remaining(at now: Date, in calendar: Calendar) -> String
    /// The next moment its text, which is the time left if `remaining` or else the percent, or a bar
    /// that grows at the fractions in `steps`, looks different. Nothing needs to run before it.
    func nextChange(after now: Date, remaining: Bool, steps: [Double], in calendar: Calendar) -> Date
}

extension Meter {
    /// Rounded down, so 100% only ever means it's over.
    func percent(at now: Date) -> Int {
        let fraction = fraction(at: now)
        // The nudge is for sums like 29 / 100, which come out a hair under 0.29.
        return fraction < 1 ? min(Int(fraction * 100 + 1e-9), 99) : 100
    }
}

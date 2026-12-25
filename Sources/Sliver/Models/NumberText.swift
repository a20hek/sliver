import Foundation

/// Numbers as this Mac writes them.
enum NumberText {
    /// "2.5", "7,500", "1,50,000".
    static func full(_ number: Double) -> String { text(number, decimals: 2, rounding: .halfUp) }

    /// Short enough for a row in the menu: "2.5", "7,500", "12.5K", "3M".
    static func short(_ number: Double) -> String {
        guard number >= 10_000 else { return full(number) }
        let (scaled, unit) = number >= 1_000_000 ? (number / 1_000_000, "M") : (number / 1000, "K")
        return text(scaled, decimals: scaled >= 100 ? 0 : 1, rounding: .down) + unit
    }

    /// Reads "10,000", "$500" and "12.5 km".
    static func value(_ text: String) -> Double? {
        let point = Character(Locale.current.decimalSeparator ?? ".")
        return Double(String(text.compactMap { character -> Character? in
            if let digit = character.wholeNumberValue, digit < 10 { return Character("\(digit)") }
            return character == point ? "." : nil
        }))
    }

    private static func text(_ number: Double, decimals: Int, rounding: NumberFormatter.RoundingMode) -> String {
        // Most goals are small whole numbers, which don't need the formatter and its language database.
        if number < 1000, number == number.rounded() { return "\(Int(number))" }
        let format = NumberFormatter()
        format.numberStyle = .decimal
        format.maximumFractionDigits = decimals
        format.roundingMode = rounding
        return format.string(from: number as NSNumber)!
    }
}

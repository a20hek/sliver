import Testing
@testable import Sliver

struct StatusItemImageTests {
    private func look(_ style: MenuBarStyle, _ text: String, _ fraction: Double) -> StatusItemImage.Look {
        .init(style, text: text, fraction: fraction)
    }

    @Test func looksTheSameUnlessWhatsDrawnChanges() {
        #expect(look(.bar, "5%", 0.5) == look(.bar, "6%", 0.5))
        #expect(look(.number, "5%", 0.1) == look(.number, "5%", 0.9))
        #expect(look(.numberAndBar, "5%", 0.5) != look(.numberAndBar, "6%", 0.5))
        #expect(look(.numberAndBar, "", 0.5) != look(.bar, "", 0.5))
        #expect(look(.bar, "", 0.5) == look(.bar, "", 0.505))
        #expect(look(.bar, "", 0.5) != look(.bar, "", 0.52))
        // Nearly full stays put until it's over, and a sliver is as wide as the bar is tall.
        #expect(look(.bar, "", 0.95) == look(.bar, "", 0.99))
        #expect(look(.bar, "", 0.99) != look(.bar, "", 1))
        #expect(look(.bar, "", 0) != look(.bar, "", 0.001))
        #expect(look(.bar, "", 0.001) == look(.bar, "", 0.1))
    }

    /// The fill moves at each of `steps`, as ProgressBar draws it, and nowhere else.
    @Test(arguments: [MenuBarStyle.numberAndBar, .bar])
    func fillMovesAtItsSteps(style: MenuBarStyle) {
        let ticks = 100_003.0, steps = StatusItemImage.steps(style)
        var last = look(style, "", 0), moves: [Double] = []
        for tick in 1..<Int(ticks) {
            let fraction = Double(tick) / ticks, now = look(style, "", fraction)
            if now != last { moves.append(fraction) }
            last = now
        }
        #expect(moves.count == steps.count + 1)
        #expect(zip(moves.dropFirst(), steps).allSatisfy { move, step in move >= step && move - step < 1 / ticks })
    }
}

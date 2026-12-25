import Foundation
import Testing
@testable import Sliver

struct GoalTests {
    private static let race = Goal(id: "r", name: "Race", aim: .date(from: moment("2026-12-15 00:00:00"),
                                                                     to: moment("2027-01-04 00:00:00")))

    @Test(arguments: [
        (0, 20, 0, "20"), (7, 20, 35, "13"), (20, 20, 100, "Done"), (25, 20, 100, "Done"), (29, 100, 29, "71"),
        (9.9, 10, 99, "0.1"), (0, 2.5, 0, "2.5"), (2_500, 10_000, 25, "7,500"), (0, 12_999, 0, "12.9K"),
        (1, 1_000_000, 0, "999K"), (0, 3_000_000, 0, "3M"),
    ] as [(Double, Double, Int, String)])
    func countsUpToANumber(done: Double, target: Double, percent: Int, remaining: String) {
        let goal = Goal(id: "g", name: "Books", aim: .number(done: done, of: target))
        #expect(goal.percent(at: christmas) == percent)
        #expect(goal.remaining(at: christmas, in: india) == remaining)
    }

    @Test func countsDownToADate() {
        let halfway = moment("2026-12-25 00:00:00")
        #expect(Self.race.percent(at: halfway) == 50)
        #expect(Self.race.remaining(at: halfway, in: india) == "10d")
    }

    @Test func survivesSaving() throws {
        for goal in [Self.race, Goal(id: "g", name: "Books", aim: .number(done: 7, of: 20))] {
            #expect(try JSONDecoder().decode(Goal.self, from: JSONEncoder().encode(goal)) == goal)
        }
    }
}

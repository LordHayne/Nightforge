// Checks LetterIndex: which letter a name stands under, where the jump leads in the grid's order,
// and where it's offered: tests/LetterJumpTest/run.sh
import Foundation

@main
struct LetterJumpTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        for (name, mark) in [("Valheim", "V"), ("anno 117", "A"), ("Ärger im Revier", "A"), ("Über den Wolken", "U"),
                             ("Étoile", "E"), ("Øksnes", "O"), ("7 Days to Die", "#"), ("[REDACTED]", "#"), ("", "#"),
                             ("  Hades II", "H"), ("The Forest", "T"), ("The Witcher 3", "T"), ("龍が如く", "#")] {
            check(LetterIndex.mark(of: name) == mark, "\(name) stands under \(mark), not \(LetterIndex.mark(of: name))")
        }
        check(LetterIndex.marks.count == 27 && LetterIndex.marks.first == "#" && LetterIndex.marks.last == "Z", "# and A–Z")

        // The grid's order, as the library sorts by name.
        let names = ["The Witcher 3", "Anno 117", "7 Days to Die", "Ärger im Revier", "Hades II", "Hollow Knight",
                     "ABZU", "Valheim", "The Forest", "1000xRESIST"]
        let order = names.indices.sorted { names[$0].localizedStandardCompare(names[$1]) == .orderedAscending }
        let shown = order.map { names[$0] }
        func jump(_ from: String, _ delta: Int) -> String? {
            LetterIndex.target(from: names.firstIndex(of: from)!, delta: delta, order: order) { names[$0] }.map { names[$0] }
        }
        func first(_ mark: String) -> String? { shown.first { LetterIndex.mark(of: $0) == mark } }

        // Every mark's games lie together, so the bar and the grid agree.
        var runs: [String] = []
        for name in shown where runs.last != LetterIndex.mark(of: name) { runs.append(LetterIndex.mark(of: name)) }
        check(runs == ["#", "A", "H", "T", "V"], "one run per letter in the grid's order: \(runs), \(shown)")

        check(jump("7 Days to Die", 1) == first("A"), "from the digits to A")
        check(jump("Anno 117", 1) == "Hades II", "from A past B–G, which have no games, to H")
        check(jump("Hollow Knight", 1) == "The Forest", "to T, where the names with \"The\" are")
        check(jump("The Witcher 3", -1) == "Hades II", "back from inside T to the first of H")
        check(jump("Hades II", -1) == first("A"), "back to A's first")
        check(jump("Valheim", 1) == nil, "nothing past the last letter")
        check(jump(shown[0], -1) == nil, "nothing before the first")
        check(jump("Hades II", 0) == nil, "no direction, no jump")
        check(LetterIndex.target(from: 99, delta: 1, order: order) { names[$0] } == order.first, "no selection in the grid: its first game")
        check(LetterIndex.target(from: 0, delta: 1, order: []) { names[$0] } == nil, "an empty grid")

        check(LetterIndex.offered(route: .library, sort: .name, search: ""), "the library by name")
        check(!LetterIndex.offered(route: .library, sort: .recent, search: ""), "not by recently played")
        check(!LetterIndex.offered(route: .library, sort: .size, search: ""), "not by size")
        check(!LetterIndex.offered(route: .library, sort: .name, search: "ha"), "not over a search's hits")
        check(!LetterIndex.offered(route: .home, sort: .name, search: ""), "not on Home")

        print(failures == 0 ? "✓ LetterJumpTest" : "\(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}

// Checks the rules of console mode's own pages (ConsoleSurface, ConsoleShelf, ConsoleMetrics, ConsoleOpeningPlan):
// tests/ConsoleSurfaceTest/run.sh
import CoreGraphics
import Foundation

@main
struct ConsoleSurfaceTest {
    static func main() {
        var failures = 0
        func check(_ condition: Bool, _ message: String) {
            if !condition {
                failures += 1
                print("✗ " + message)
            }
        }

        // When the pages of their own show.
        check(ConsoleSurface.shows(consoleMode: true, firstStart: false, empty: false), "console mode, games there: its own pages")
        check(!ConsoleSurface.shows(consoleMode: false, firstStart: false, empty: false), "at the desk Nightforge stays as it is")
        check(!ConsoleSurface.shows(consoleMode: true, firstStart: true, empty: false), "the first start keeps its explaining pages")
        check(!ConsoleSurface.shows(consoleMode: true, firstStart: false, empty: true), "an empty library says what to do")

        // Home's row: the chosen one at the margin, the others after it without touching, the ones before out of the way.
        check(ConsoleSurface.rowOffset(0) == 0, "the chosen cover stands at the margin")
        check(ConsoleSurface.rowOffset(1) >= 196, "the next cover starts after the chosen one's width")
        for distance in 1...10 {
            check(ConsoleSurface.rowOffset(distance + 1) - ConsoleSurface.rowOffset(distance) >= 166, "covers \(distance) and \(distance + 1) don't touch")
        }
        check(ConsoleSurface.rowOffset(-1) + 166 <= 0, "the one before it ends left of the margin")
        check(ConsoleSurface.rowOffset(9) + 100 > 1920 - 166 - 100, "the row runs past the screen's right edge")
        check(ConsoleSurface.rowOpacity(0) == 1 && ConsoleSurface.rowOpacity(-1) < 0.5 && ConsoleSurface.rowOpacity(-2) == 0, "what lies behind steps back")
        check(ConsoleSurface.rowPlaces(around: 0, count: 1) == 0...0, "one tile alone")
        check(ConsoleSurface.rowPlaces(around: 0, count: 30) == 0...10, "at the start: from the first one on")
        check(ConsoleSurface.rowPlaces(around: 29, count: 30) == 27...29, "at the end: nothing past the last tile")
        for place in 0..<12 { check(ConsoleSurface.rowPlaces(around: place, count: 12).contains(place), "place \(place) is drawn itself") }

        // The library.
        check(ConsoleSurface.columns == 7, "seven covers in a row (Thomas, 24.12.2026)")
        let wide = CGFloat(ConsoleSurface.columns) * 208 + CGFloat(ConsoleSurface.columns - 1) * 44
        check(wide == 1920 - 200, "seven covers and their gaps fill the page between its margins, not a point more")
        check(!ConsoleSurface.nameRunsLeft(column: 0) && !ConsoleSurface.nameRunsLeft(column: 4), "a name runs to the right while it has room")
        check(ConsoleSurface.nameRunsLeft(column: 5) && ConsoleSurface.nameRunsLeft(column: 6), "in the last two columns it runs to the left")
        check(ConsoleSurface.anchor(top: 0, row: 400, list: 800) == 0, "a row at the list's top edge")
        let anchor = ConsoleSurface.anchor(top: 40, row: 400, list: 800)
        check(abs(anchor * (800 - 400) - 40) < 0.001, "a row 40 points under the edge, whatever the list's height")
        check(ConsoleSurface.anchor(top: 40, row: 900, list: 800) == 0, "a row taller than the list starts at its top")
        check(ConsoleSurface.anchor(top: 900, row: 400, list: 800) == 1, "never past the list's end")

        // The quiet tools.
        let faint = ConsoleSurface.tools(controller: true, highlightThere: false)
        check(faint >= 0.4 && faint < 1, "with the pad at rest: in sight, fainter than the rest")
        check(ConsoleSurface.tools(controller: true, highlightThere: true) == 1, "the highlight up there: whole")
        check(ConsoleSurface.tools(controller: false, highlightThere: false) == 1, "without a pad they are always whole for the mouse")
        check(ConsoleSurface.tools(controller: true, highlightThere: false, inUse: true) == 1, "a filter that is set stays whole")

        check(ConsoleSurface.searchWidth(page: 1720, shelves: 660, chips: 350, gap: 40, wanted: 438) == 438, "room for the search as wide as it likes")
        check(ConsoleSurface.searchWidth(page: 1720, shelves: 900, chips: 420, gap: 40, wanted: 520) == 340, "less room: it is narrower")
        check(ConsoleSurface.searchWidth(page: 1720, shelves: 1100, chips: 570, gap: 40, wanted: 520) == nil, "no room: it goes, the page stays put")
        check(ConsoleSurface.searchWidth(page: 1720, shelves: 200, chips: 0, gap: 40, wanted: 520) == 520, "while searching it has all the room")

        // One line on Home, the most urgent first.
        check(ConsoleSurface.line { _ in false } == .standing, "nothing to say: when it was last played and how large it is")
        check(ConsoleSurface.line { _ in true } == .starting, "the start goes before everything")
        check(ConsoleSurface.line { $0 == .battery || $0 == .noSpace } == .noSpace, "no room for the download goes before the battery")
        check(ConsoleSurface.line { $0 == .running || $0 == .hot } == .running, "a running game says so")

        // A game's page: its first screen comes back whole for its own buttons, further down the page follows the highlight.
        check(["play", "detail.options", "detail.more", "detail.shot.3", "detail.redownload"].allSatisfy(ConsoleSurface.onFirstScreen), "the first screen's buttons")
        check(!["detail.below", "detail.store.1", "detail.thisGame.change", "top.home"].contains(where: ConsoleSurface.onFirstScreen), "what stands further down")

        // The drawing's measures on real screens.
        let tv = ConsoleMetrics(size: CGSize(width: 1920, height: 1080))
        check(tv.unit == 1 && tv(196) == 196 && tv.type(26) == 26, "1080p is the drawing itself")
        check(tv.mark == CGRect(x: 104, y: 46, width: 36, height: 48), "the header's N where the opening's N lands")
        check(ConsoleMetrics(size: CGSize(width: 3840, height: 2160)).unit == 2, "4K at full resolution: twice as large, not twice as much")
        let mac = ConsoleMetrics(size: CGSize(width: 1512, height: 982))
        check(abs(mac.unit - 1512.0 / 1920) < 0.001, "a MacBook's screen: its width decides, nothing runs off the side")
        check(ConsoleMetrics(size: CGSize(width: 3440, height: 1440)).unit == 1440.0 / 1080, "an ultrawide one: its height decides")
        check(ConsoleMetrics(size: CGSize(width: 640, height: 400)).unit == 0.5, "never smaller than half")
        let larger = ConsoleMetrics(size: tv.size, larger: true)
        check(larger.type(26) > tv.type(26) && larger(196) == tv(196), "larger text makes the words larger, not the covers")

        // The shelves.
        check(ConsoleShelf.offered(installed: 3, later: 2) == [.installed, .all, .later], "installed first, then all, then play later")
        check(ConsoleShelf.offered(installed: 0, later: 0) == [.all], "an empty shelf isn't offered")
        check(ConsoleShelf.shown(.later, offered: [.installed, .all]) == .all, "a shelf that emptied gives way to all games")
        check(ConsoleShelf.step(1, from: .installed, offered: [.installed, .all]) == .all, "R2: the next shelf")
        check(ConsoleShelf.step(1, from: .all, offered: [.installed, .all]) == nil, "R2 at the last one: it stays")
        check(ConsoleShelf.step(-1, from: .installed, offered: [.installed, .all]) == nil, "L2 at the first one: it stays")
        check(ConsoleShelf.step(-1, from: .later, offered: [.installed, .all]) == nil, "from a shelf that is gone no step")

        // The opening.
        func plays(turnedOn: Bool = false, atStart: Bool = false, firstStart: Bool = false, gameOn: Bool = false, starting: Bool = false,
                   window: Bool = true) -> Bool {
            ConsoleOpeningPlan.plays(turnedOn: turnedOn, atStart: atStart, firstStart: firstStart, gameOn: gameOn, starting: starting, windowThere: window)
        }
        check(plays(turnedOn: true), "switched on: the opening")
        check(plays(atStart: true), "Nightforge starts in console mode: the opening")
        check(!plays(), "no occasion, no opening")
        check(!plays(turnedOn: true, gameOn: true) && !plays(atStart: true, gameOn: true), "never over a game")
        check(!plays(atStart: true, starting: true), "never over a game's start")
        check(!plays(atStart: true, firstStart: true), "never over the first start's pages")
        check(!plays(turnedOn: true, window: false), "never without the window")
        let plan = ConsoleOpeningPlan.self
        // The light waits for the TV (24.12.2026: it ran on the Mac's screen).
        check(!plan.waits(for: 0, ready: true, tvBusy: false), "the window is in place: at once")
        check(plan.waits(for: 4, ready: false, tvBusy: false) && !plan.waits(for: 6, ready: false, tvBusy: false), "not in place: five seconds at most")
        check(plan.waits(for: 60, ready: false, tvBusy: true), "a receiver gone for 43 seconds, and its picture after that: it waits")
        check(!plan.waits(for: 81, ready: false, tvBusy: true), "… but not for ever")
        for (name, span) in [("beam", plan.beam), ("seam", plan.seam), ("metal", plan.metal), ("journey", plan.journey), ("seamOut", plan.seamOut),
                             ("metalOut", plan.metalOut), ("nightOut", plan.nightOut), ("markIn", plan.markIn)] {
            check(span.length > 0, "\(name) takes time")
        }
        check(max(plan.beam.to, plan.seam.to, plan.metal.to) <= plan.stands, "the N is whole before it leaves")
        check(max(plan.journey.to, plan.seamOut.to, plan.metalOut.to, plan.nightOut.to, plan.markIn.to) <= plan.end, "everything has ended at the end")
        check(plan.markIn.to <= plan.metalOut.from, "the header's N is there before the one that lands goes: never a gap, never none")
        check(plan.stands + plan.end <= 2.6, "two and a half seconds, not a film")
        check(!plan.leaves(after: 1, libraryThere: true), "it stands its time")
        check(plan.leaves(after: plan.stands, libraryThere: true), "the library is there: it goes")
        check(!plan.leaves(after: 3, libraryThere: false), "the library is still being read: the N waits")
        check(plan.leaves(after: plan.longestWait, libraryThere: false), "but not for ever")
        check(plan.stillIn + plan.stillStands + plan.stillOut < plan.stands + plan.end, "with “Reduce motion” it is shorter, not longer")

        // The way back, before the Mac sleeps.
        for (name, span) in [("closeNight", plan.closeNight), ("closeMark", plan.closeMark), ("closeBeam", plan.closeBeam), ("closeSeam", plan.closeSeam),
                             ("closeMetal", plan.closeMetal), ("closeBlack", plan.closeBlack)] {
            check(span.length > 0 && span.to <= plan.closed, "\(name) takes time and has ended when the Mac is told to sleep")
        }
        check(plan.closeMark.to <= plan.closeBeam.from && plan.closeMark.to <= plan.closeSeam.from, "the light leaves an N that stands")
        check(plan.closeBeam.to <= plan.closeBlack.to, "the light is gone before it's black")
        check(plan.closed <= 1.5, "a good night, not a film")
        check(plan.closeHolds < plan.closed / 2, "a press in time still calls the sleep off")

        guard failures == 0 else {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ console mode's pages, shelves and opening")
    }
}

// The curtain's count of tries, its clock since Play and the word on a long first start (CurtainCount), from the
// starts of 13.12.2026 (Batman: Arkham Asylum 2:20 min with no window, Far Cry 3, CS2's three ways): tests/CurtainCountTest/run.sh
import Foundation

@main
struct CurtainCountTest {
    nonisolated(unsafe) static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        // The count: the first try says nothing, the second says "Try 2 of 3".
        var ways: [String] = []
        let first = CurtainCount.note(&ways, way: "dxmt")
        check(first == 1 && CurtainCount.tryText(number: first, total: 3) == nil, "the first try has no count")
        check(CurtainCount.note(&ways, way: "dxmt") == 1, "the same way once more is no new try")
        let second = CurtainCount.note(&ways, way: "dxvk")
        check(second == 2, "another way: try 2")
        check(CurtainCount.tryText(number: second, total: 3) == L10n.t("Try %lld of %lld", 2, 3), "try 2 of 3 said")
        check(CurtainCount.tryText(number: 3, total: 3) == L10n.t("Try %lld of %lld", 3, 3), "the last one too")
        check(CurtainCount.tryText(number: 2, total: nil) == nil, "no ladder to count on: no count")
        check(CurtainCount.tryText(number: 4, total: 3) == nil, "never more tries than the total")

        // The total: the ladder, stretched by what the diagnosis adds (Far Cry 3), never for a way that is kept.
        check(CurtainCount.total(ladder: 3, number: 2, locked: false) == 3, "the ladder's length")
        check(CurtainCount.total(ladder: 3, number: 4, locked: false) == 4, "past its end the total stretches")
        check(CurtainCount.total(ladder: 3, number: 2, locked: true) == nil, "anti-cheat: the way never changes, no count")
        check(CurtainCount.total(ladder: 1, number: 1, locked: false) == nil, "one way only: no count")
        check(CurtainCount.total(ladder: 0, number: 1, locked: false) == nil, "chosen by hand: no ladder")

        // The clock: quiet at first, then running by the second; Batman's 2:20 min and 156 s.
        check(CurtainCount.line(tries: nil, elapsed: 5) == nil, "a quick start stays calm: no line")
        check(CurtainCount.line(tries: nil, elapsed: CurtainCount.clockAfter - 1) == nil, "just before the clock")
        check(CurtainCount.line(tries: nil, elapsed: CurtainCount.clockAfter) == "0:20", "the clock from 20 s")
        check(CurtainCount.line(tries: nil, elapsed: 140) == "2:20", "Batman at 2:20")
        check(CurtainCount.line(tries: nil, elapsed: 156.9) == "2:36", "whole seconds, rounded down")
        check(CurtainCount.line(tries: nil, elapsed: 141) != CurtainCount.line(tries: nil, elapsed: 140), "it changes every second")
        check(CurtainCount.clock(3725) == "1:02:05", "past an hour")
        check(CurtainCount.clock(-3) == "0:00", "never negative")
        let tries = CurtainCount.tryText(number: 2, total: 3)
        check(CurtainCount.line(tries: tries, elapsed: 3) == tries, "the count alone while the start is young")
        check(CurtainCount.line(tries: tries, elapsed: 65) == (tries ?? "") + " · 1:05", "the count and the time in one line")

        // The long first start: said from the files, before it begins.
        var batman = GameAnalysis()
        batman.apis = [.d3d9]
        batman.is64Bit = false
        batman.engine = .unreal
        batman.engineVersion = "3"
        check(CurtainCount.longFirstStart(analysis: batman, graphics: .wined3d, confirmed: false), "Batman: 32 bit on WineD3D, Unreal 3")
        check(!CurtainCount.longFirstStart(analysis: batman, graphics: .wined3d, confirmed: true), "a way that showed a picture before: no word")
        var thirtyTwo = GameAnalysis()
        thirtyTwo.apis = [.d3d9]
        thirtyTwo.is64Bit = false
        check(CurtainCount.longFirstStart(analysis: thirtyTwo, graphics: .wined3d, confirmed: false), "32 bit on WineD3D")
        check(!CurtainCount.longFirstStart(analysis: thirtyTwo, graphics: .dxvk, confirmed: false), "32 bit on another layer: not this rule")
        var unreal3 = GameAnalysis()
        unreal3.engine = .unreal
        unreal3.engineVersion = "3"
        check(CurtainCount.longFirstStart(analysis: unreal3, graphics: .dxvk, confirmed: false), "Unreal 3 on any layer")
        var unreal4 = GameAnalysis()
        unreal4.engine = .unreal
        unreal4.engineVersion = "4.27"
        unreal4.is64Bit = true
        check(!CurtainCount.longFirstStart(analysis: unreal4, graphics: .d3dmetal, confirmed: false), "Deliver Us Mars (Unreal 4.27, 64 bit): no")
        check(!CurtainCount.longFirstStart(analysis: nil, graphics: .wined3d, confirmed: false), "nothing known: no word")

        // The word reaches the curtain under its line, behind the player's questions and the phase's own sentence.
        let said = LibraryModel.curtainDetail(sentence: nil, asks: false, longStart: true)
        check(said == CurtainCount.longStartSentence, "the long start's sentence under the line")
        check(LibraryModel.curtainDetail(sentence: nil, asks: false, longStart: false) == nil, "none without the files' word")
        check(LibraryModel.curtainDetail(sentence: "Its window is open.", asks: false, longStart: true) == "Its window is open.",
              "the phase's own sentence comes first")
        check(LibraryModel.curtainDetail(sentence: nil, asks: true, longStart: true) != CurtainCount.longStartSentence,
              "a question of the game's: its words only")
        check(LibraryModel.curtainDetail(sentence: nil, asks: false, firstTime: true, longStart: true) == CurtainCount.longStartSentence,
              "the specific word before the general one")

        if failures == 0 { print("CurtainCountTest: alles gut") } else { print("CurtainCountTest: \(failures) rot"); exit(1) }
    }
}

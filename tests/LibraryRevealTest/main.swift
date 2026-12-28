// Checks LibraryReveal: owned games counted by level, store hits and demos of games not owned left
// out, games that don't run split into GeForce Now and VR, the headline: tests/LibraryRevealTest/run.sh
import Foundation

@main
struct LibraryRevealTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func game(_ id: Int, _ install: InstallState = .installed, vr: Bool = false, cloud: Bool = false, demoOf: Int? = nil) -> Game {
        var game = Game(appID: id, name: "Game \(id)", bottle: Engine.bottle, steamRoot: Engine.bottle.url, steamExeWindowsPath: "",
                        installDir: Engine.bottle.url, sizeOnDisk: 0)
        game.install = install
        game.isVROnly = vr
        game.demoOf = demoOf
        if cloud { game.antiCheatBlock = AntiCheatBlock(antiCheat: ["EAC"], geforceNow: "x") }
        return game
    }

    static func main() {
        let reveal = LibraryReveal([
            (game(1), .great), (game(2), .great), (game(3), .tweaks), (game(4, .notInstalled), .untested),
            (game(5, .notInstalled, cloud: true), .no), (game(6, .notInstalled, vr: true), .notYet), (game(7, .notInstalled), .no),
            (game(8, .inStore), .great), (game(9, .notInstalled, demoOf: 900), .untested),
            (game(10, .notInstalled), .notYet),
        ])
        check(reveal.total == 8, "owned games only: \(reveal.total)")
        check(reveal.later == 2 && reveal.no == 2 && reveal.running == 3, "two that don't start yet, apart from the two that don't run")
        check(reveal.running == 3, "great and tweaks run: \(reveal.running)")
        check(reveal.untested == 1 && reveal.no == 2, "untested 1, not running 2")
        check(reveal.cloud == 1 && reveal.vr == 1, "one on GeForce Now, one VR: \(reveal.cloud) \(reveal.vr)")
        check(LibraryReveal([]).total == 0, "an empty library")
        check(reveal.headline == L10n.t("%ld of your %ld games run here", 3, 8), "the headline: \(reveal.headline)")
        check(LibraryReveal(great: 1, later: 1) != LibraryReveal(great: 1), "a game that waits makes another reveal")
        check(LibraryReveal(great: 1).headline == L10n.t("Your game runs here"), "one game: \(LibraryReveal(great: 1).headline)")
        check(LibraryReveal(later: 1).headline == L10n.t("1 game in your library"), "one that doesn't run yet isn't said to: \(LibraryReveal(later: 1).headline)")
        check(LibraryReveal(great: 1, later: 3).headline == L10n.t("1 of your %ld games runs here", 4), "one of several")
        check(LibraryReveal().headline == L10n.t("Steam is connected"), "no games: Steam is connected")

        print(failures == 0 ? "✓ LibraryReveal" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

// Checks whose settings a background Steam takes in console mode (NextSteamGame) and Steam's class of service behind its
// test switch (SteamQoS): tests/NextSteamGameTest/run.sh
import Foundation

@main
struct NextSteamGameTest {
    static func main() {
        TestDefaults.useWorkFolder()
        var failures = 0
        func check(_ condition: Bool, _ message: String) {
            if !condition {
                failures += 1
                print("✗ " + message)
            }
        }
        typealias Entry = NextSteamGame.Entry

        // "Continue playing": Home's rail up to where "To start with" begins, only games of the Windows Steam.
        let rail = [Entry(key: "steam:mac", windowsSteam: false), Entry(key: "steam:1", windowsSteam: true),
                    Entry(key: "epic:a", windowsSteam: false), Entry(key: "steam:2", windowsSteam: true),
                    Entry(key: "steam:3", windowsSteam: true)]
        check(NextSteamGame.continuing(rail: rail, startersFrom: 4) == ["steam:1", "steam:2"],
              "only the Windows Steam's games, before \"To start with\"")
        check(NextSteamGame.continuing(rail: rail, startersFrom: nil) == ["steam:1", "steam:2", "steam:3"], "no starters: the whole rail")
        check(NextSteamGame.continuing(rail: rail, startersFrom: 0).isEmpty, "only starters (a new library): nothing continues")
        check(NextSteamGame.continuing(rail: rail, startersFrom: 99) == ["steam:1", "steam:2", "steam:3"], "a start past the end: the rail")
        check(NextSteamGame.continuing(rail: [], startersFrom: nil).isEmpty, "an empty Home")

        // The pick: console mode only, the first whose settings are known.
        let known: Set = ["steam:2", "steam:3"]
        check(NextSteamGame.pick(consoleMode: true, continuing: ["steam:1", "steam:2", "steam:3"], remembered: known.contains) == "steam:2",
              "the first under Continue playing whose settings are known (steam:1 never started here)")
        check(NextSteamGame.pick(consoleMode: false, continuing: ["steam:2"], remembered: known.contains) == nil,
              "outside console mode: the game started last, as before")
        check(NextSteamGame.pick(consoleMode: true, continuing: ["steam:1"], remembered: known.contains) == nil,
              "none known: the game started last")
        check(NextSteamGame.pick(consoleMode: true, continuing: [], remembered: { _ in true }) == nil, "nothing continues: nothing to pick")

        // Only a Steam that isn't running, with no game under it; not known counts as no.
        check(NextSteamGame.mayTake(steamRunning: false, windowsGameRunning: false), "Steam not running, no game: it may")
        check(!NextSteamGame.mayTake(steamRunning: true, windowsGameRunning: false), "a running Steam keeps the settings it started with")
        check(!NextSteamGame.mayTake(steamRunning: false, windowsGameRunning: true), "a game running: Retina or msync would end its session")
        check(!NextSteamGame.mayTake(steamRunning: nil, windowsGameRunning: false)
              && !NextSteamGame.mayTake(steamRunning: false, windowsGameRunning: nil), "no process list: nothing changes")

        // Steam's class of service: only with the test switch.
        check(SteamQoS.forSteam(switchedOn: false) == nil, "switch off: as macOS gives it, as before")
        check(SteamQoS.forSteam(switchedOn: true) == .userInitiated, "switch on: user-initiated")
        #if !NIGHTFORGE_RELEASE
        check(!SteamQoS.switchedOn(), "the switch is off unless set")
        UserDefaults.standard.set(true, forKey: SteamQoS.testUserInitiatedKey)
        check(SteamQoS.switchedOn(), "defaults write … gameTest.steamUserInitiated -bool true switches it on")
        UserDefaults.standard.removeObject(forKey: SteamQoS.testUserInitiatedKey)
        check(!SteamQoS.switchedOn(), "defaults delete ends it")
        #endif

        if failures == 0 { print("✓ NextSteamGame and SteamQoS") }
        exit(failures == 0 ? 0 : 1)
    }
}

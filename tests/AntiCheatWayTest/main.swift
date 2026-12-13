// What a game with an anti-cheat gets (AntiCheatWay, docs/ENTWURF-SMARTER-START.md 3.6): a profile's way first, one way
// only where there is none, said before the first start and – when it fails – at the curtain: tests/AntiCheatWayTest/run.sh
import Foundation

@main
struct AntiCheatWayTest {
    nonisolated(unsafe) static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func profile(_ json: String) -> GameProfile? { try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }

    static func main() {
        // Locked: anything that says an anti-cheat is there.
        check(AntiCheatWay.locked(profile: nil, blocked: false, filesAntiCheat: ["Easy Anti-Cheat"]), "files with an anti-cheat lock")
        check(AntiCheatWay.locked(profile: nil, blocked: true, filesAntiCheat: []), "a block locks")
        check(AntiCheatWay.locked(profile: profile(#"{"antiCheatOnline": ["BattlEye"]}"#), blocked: false, filesAntiCheat: []), "a profile's online anti-cheat locks")
        check(!AntiCheatWay.locked(profile: profile(#"{"graphics": "dxmt"}"#), blocked: false, filesAntiCheat: []), "no anti-cheat, no lock")

        // One way only: locked, no profile way, not started with a way yet.
        check(AntiCheatWay.oneWayOnly(locked: true, profileWay: nil, started: false), "locked, no profile way: one way")
        check(!AntiCheatWay.oneWayOnly(locked: true, profileWay: .d3dmetal, started: false), "a profile's way is the way, no notice")
        check(!AntiCheatWay.oneWayOnly(locked: true, profileWay: nil, started: true), "after a first start the notice is gone")
        check(!AntiCheatWay.oneWayOnly(locked: false, profileWay: nil, started: false), "no anti-cheat, the usual ladder")

        // The page's sentence: added to a note, alone where there is none, not where the game is stopped anyway.
        let tweaks = Compatibility(level: .tweaks, note: "A note.")
        check(AntiCheatWay.addingSentence(to: tweaks, oneWay: true).note == "A note. " + AntiCheatWay.pageSentence, "the sentence follows the note")
        let untested = Compatibility(level: .untested)
        check(AntiCheatWay.addingSentence(to: untested, oneWay: true).note == AntiCheatWay.pageSentence, "alone where there is no note")
        check(AntiCheatWay.addingSentence(to: untested, oneWay: false) == untested, "not said where more ways follow")
        let blocked = Compatibility(level: .no, note: "x")
        check(AntiCheatWay.addingSentence(to: blocked, oneWay: true) == blocked, "a stopped game has its own reason")

        // The curtain: a locked game that gave up says why no second try comes; others say what they said.
        check(LaunchRepair.after(.giveUp, locked: true) == .guarded && LaunchRepair.after(.noOtherWay, locked: true) == .guarded,
              "an anti-cheat game's end says why")
        check(LaunchRepair.after(.giveUp) == .gaveUp && LaunchRepair.after(.noOtherWay) == .noOtherWay, "others as before")
        check(LaunchRepair.after(.keepsItsPlace, locked: true) == .keptPlace, "a proven way keeping its place is told as before")
        check(LaunchRepair.guarded.endsStart && LaunchRepair.guarded.detail == L10n.t("A game with an anti-cheat gets only one try."),
              "the end stands on the curtain with its reason")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        check(AntiCheatWay.pageSentence == "Nightforge probiert hier nur einen Weg." && LaunchRepair.guarded.title == "Das hat nicht geklappt."
              && LaunchRepair.guarded.detail == "Ein Spiel mit Anti-Cheat bekommt nur einen Versuch.", "the German words")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)

        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }
}

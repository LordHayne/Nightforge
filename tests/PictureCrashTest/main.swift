import Foundation

/// PictureCrash: a crash right after the first picture that leaves nothing but Wine's word in the log – SOMA on 30.12.2026,
/// ten seconds to its picture and gone in the same second, counted as a start that had shown one.
@main
struct PictureCrashTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if condition { print("  ✓ \(message)") } else { failures += 1; print("  ✗ \(message)") }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        whoseLine()
        whoseEnd()
        whatFollows()
        whoAsks()
        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }

    static let soma: Set<String> = ["SOMA.exe", "Launcher.exe"]

    static func loaded(_ pid: String, _ tid: String, _ path: String) -> String {
        "\(pid):\(tid):trace:loaddll:build_module Loaded L\"\(path.replacingOccurrences(of: "\\", with: "\\\\"))\" at 0000000140000000: native"
    }

    static func crash(_ tid: String, _ what: String = "page fault on read access to 6465727265666564") -> String {
        "wine: Unhandled \(what) at address 00000001402A53A1 (thread \(tid)), starting debugger..."
    }

    static func told(_ lines: String..., programs: Set<String> = soma) -> Bool {
        PictureCrash.isTold(in: lines.joined(separator: "\n"), programs: programs)
    }

    // MARK: - Whose line it is

    static func whoseLine() {
        let game = loaded("1014", "1018", #"Z:\Volumes\Games\SOMA\SOMA.exe"#)
        let helper = loaded("0a10", "0a14", #"C:\Program Files (x86)\Steam\bin\cef\cef.win7x64\steamwebhelper.exe"#)
        check(told(game, crash("1018")), "SOMA's own thread, as its log had it")
        check(told(game, crash("1018"), "00f4:00f8:trace:loaddll:build_module Loaded L\"C:\\\\windows\\\\system32\\\\winedbg.exe\" at 1: builtin"),
              "Wine's debugger after it changes nothing")
        check(told(helper, game, crash("1018"), crash("0a14")), "… nor another program's crash beside it")
        check(told(game, crash("1018", "exception 0xe06d7363")) && told(game, crash("1018", "illegal instruction")), "whatever the error")
        check(told(game.uppercased().replacingOccurrences(of: ":TRACE:LOADDLL:BUILD_MODULE LOADED L", with: ":trace:loaddll:build_module Loaded L"),
                   crash("1018")), "a name in other letters")
        check(told(game, crash("2b3c")), "a thread that never wrote a line: a game's worker, taken for the game's")
        check(!told(helper, game, crash("0a14")), "Steam's helper crashed: not the game")
        // Steam ran before the game: its lines are there, its program's name isn't.
        check(!told("0a10:0a14:trace:loaddll:build_module Loaded L\"C:\\\\windows\\\\system32\\\\d3d9.dll\" at 1: builtin", game, crash("0a14")),
              "a program that ran before the start: not the game")
        check(!told(game), "no crash line")
        check(!told(game, "0a10:0a14:err:module:import_dll Library X.dll not found"), "an error that ends nothing")
        check(!told(crash("1018"), programs: []), "a game whose programs aren't known, a Mac version: nothing to go by")
        check(told("25605.152:1014:1018:" + game.dropFirst("1014:1018:".count), crash("1018"))
              && !told("25605.152:0a10:0a14:" + helper.dropFirst("0a10:0a14:".count), crash("0a14")), "with +timestamp's seconds in front")
        // Numbers are given again: the thread's last process counts.
        check(!told(game, loaded("0a10", "1018", #"C:\Program Files (x86)\Steam\steam.exe"#), crash("1018")), "a thread's number taken over by another program")
        check(told([game, crash("1018")].joined(separator: "\r\n")), "lines that end the Windows way")
        check(GameLog.crashed(in: crash("1018")), "GameLog.crashed knows the line too")
    }

    // MARK: - Whose end it is

    static func whoseEnd() {
        func counts(_ told: Bool = true, after: TimeInterval? = 0, quit: Bool = false, question: Bool = false, hands: Bool = false,
                    calledOff: Bool = false, starter: Bool = false) -> Bool {
            PictureCrash.counts(told: told, pictureFor: after, quitThroughNightforge: quit, atOwnQuestion: question, atControls: hands,
                                calledOff: calledOff, throughStarter: starter)
        }
        check(counts() && counts(after: nil), "SOMA: gone 0 s after its picture, Wine's word in the log")
        check(counts(after: PictureCrash.soon) && !counts(after: PictureCrash.soon + 1), "within seconds, no longer")
        check(PictureCrash.soon > 21 && PictureCrash.soon < LaunchHealth.briefPicture, "the crashes seen lie within it, and it stays below a picture that stood")
        check(!counts(false), "no word of a crash: an end like GTFO's, as before")
        check(!counts(quit: true), "Quit Game: the player's end")
        check(!counts(question: true), "closed at a question of its own: the player's choice")
        check(!counts(hands: true), "a key, the mouse or the pad since the picture – ⌘Q, Alt+F4, the menu: never a crash")
        check(!counts(calledOff: true), "Play pressed again: nobody saw the hands")
        check(!counts(starter: true), "another company's launcher opens the game and goes: never a crash")
        // The hands as the watches keep them.
        let shown = Date(timeIntervalSince1970: 1_000_000)
        var hands = HandsWatch()
        hands.look(at: shown.addingTimeInterval(5), idle: 60, gone: false)
        check(counts(hands: hands.atControls(since: shown)), "nobody touched anything since Play: the crash counts")
        hands.look(at: shown.addingTimeInterval(10), idle: 1, gone: true)
        check(!counts(after: 9, hands: hands.atControls(since: shown)), "⌘Q, and the first look finds the game gone: the player's")
        var before = HandsWatch()
        before.look(at: shown.addingTimeInterval(2), idle: 8, gone: true)
        check(counts(hands: before.atControls(since: shown)), "the press on Play before the picture is no end")
    }

    // MARK: - What the way and the record take from it

    static func whatFollows() {
        let game = GameID.epic("Emu")
        let ways = [LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxvk)]
        LaunchHealth.reset(game)
        _ = LaunchHealth.endedBriefly(game, ways, way: ways[0].id, crashReport: true)
        check(LaunchHealth.current(game, ways).index == 1 && LaunchHealth.picturedWay(game, ways) == nil,
              "the next start takes the next way, and the one that crashed isn't kept as the one with a picture")
        LaunchHealth.reset(game)
        _ = LaunchHealth.endedBriefly(game, ways, way: ways[0].id)
        check(LaunchHealth.picturedWay(game, ways) == 0, "an end without a crash keeps it, as before")
        LaunchHealth.reset(game)

        let reasons = StartEvidence.Reason.self
        func proof(_ reason: String?) -> StartEvidence.Proof? {
            StartEvidence.proofs([StartEvidence.Entry(at: Date(), game: "epic.Emu", event: .started, way: "dxmt"),
                                  ended("epic.Emu", "dxmt", reason)])["epic.Emu"]
        }
        func ended(_ game: String, _ way: String, _ reason: String?) -> StartEvidence.Entry {
            var entry = StartEvidence.Entry(at: Date(), game: game, event: .ended, way: way)
            (entry.reason, entry.picture, entry.seconds) = (reason, true, 19)
            return entry
        }
        check(proof(reasons.crashedSoon)?.picture.isEmpty == true && proof(reasons.crashReport)?.picture.isEmpty == true,
              "on record a crash after the picture speaks for no way")
        check(proof("ended shortly after its first picture")?.picture == ["dxmt"] && proof(nil)?.picture == ["dxmt"], "any other end after one does, as before")
        check(proof(reasons.crashedSoon)?.worked.isEmpty == true && proof(reasons.crashedSoon)?.failed.isEmpty == true, "no way that worked, and none that failed")
    }

    // MARK: - Who asks

    static func whoAsks() {
        func source(_ name: String) -> String { (try? String(contentsOfFile: "Sources/Nightforge/\(name).swift", encoding: .utf8)) ?? "" }
        let model = source("LibraryModel"), run = source("GameTestRun")
        func count(_ part: String, in text: String) -> Int { text.components(separatedBy: part).count - 1 }
        check(count("PictureCrash.counts(", in: model) == 2 && count("PictureCrash.isTold(", in: model) == 2, "the start loop and the watch ask the rule")
        check(count("throughStarter: throughStarter)", in: model) >= 2, "… and say whether a launcher is between")
        check(count("wineCrash: wineCrash, playerAtIt: atIt)", in: model) == 2, "… and the way hears of it, both times")
        check(count("wineCrash ? StartEvidence.Reason.crashedSoon", in: model) == 2, "… and the record, both times")
        check(model.contains("crashReport: crashReport || wineCrash"), "for the way it is what a crash report is")
        check(model.contains("atControls: atIt, calledOff: nextPlay, throughStarter: throughStarter)"), "in the watch a new Play takes the rule back")
        check(count("PictureCrash.counts(", in: run) == 1 && run.contains("seen.crashedOnPicture = PictureCrash.counts("), "the game test asks it too")
        // The test's own Quit Game comes after: asked then, every crash would be the player's end.
        if let asked = run.range(of: "quitByPlayer = LaunchHealth.quitByPlayer("), let quits = run.range(of: "if await !quit(game) {") {
            check(asked.lowerBound < quits.lowerBound, "the game test asks for the player's quit before it quits the game itself")
        } else {
            check(false, "the game test's quit in GameTestRun")
        }
    }
}

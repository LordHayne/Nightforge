// Checks starts through another company's launcher (package 7): Starters, LogProcesses.withoutStarters, the graphics
// signs without a launcher's lines, StarterWait's decisions, the launcher's windows, the processes that are the game's,
// the way out on the curtain and Steam's log at the next Play: tests/StarterWaitTest/run.sh
import AppKit
import CoreGraphics
import Foundation

@main
struct StarterWaitTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let play = Date(timeIntervalSince1970: 1_800_000_000)
    static func at(_ seconds: Double) -> Date { play.addingTimeInterval(seconds) }
    static let ubisoft = "Ubisoft Connect"

    static func seen(_ pid: pid_t, _ family: String = ubisoft, started: Double?, window: Int? = nil) -> StarterWait.Seen {
        StarterWait.Seen(pid: pid, family: family, started: started.map(at), window: window)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        families()
        logLines()
        farCry3()
        signIn()
        update()
        starterEnds()
        withoutStarter()
        words()
        windows()
        processes()
        rockstar()
        eaApp()
        hold()
        untouched()
        wayOut()
        review()
        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: Which programs are a launcher's

    static func families() {
        check(Starters.family(ofPath: #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\UplayWebCore.exe"#) == ubisoft,
              "Ubisoft Connect's Chromium window by its folder")
        check(Starters.family(ofPath: "upc.exe") == ubisoft && Starters.family(ofPath: "UPC.EXE") == ubisoft, "… and by its name alone, in any case")
        check(Starters.family(ofPath: #"C:\Program Files\Rockstar Games\Launcher\Launcher.exe"#) == "Rockstar Games Launcher",
              "Rockstar's Launcher.exe by its folder")
        check(Starters.family(ofPath: "launcher.exe") == nil, "a bare Launcher.exe is anyone's: not taken for a launcher")
        check(Starters.family(ofPath: #"C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EADesktop.exe"#) == "EA app", "the EA app")
        check(Starters.family(ofPath: "c:/program files (x86)/origin/origin.exe") == "EA app", "Origin, with slashes")
        check(Starters.family(ofPath: #"Z:\Games\steamapps\common\Far Cry 3\bin\farcry3_d3d11.exe"#) == nil, "the game is no launcher")
        check(Starters.family(ofPath: #"C:\windows\system32\d3d9.dll"#) == nil, "nor is Windows")
        let command = #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\upc.exe uplay://launch/46/0"#
        check(Starters.program(ofCommand: command) == #"c:\program files (x86)\ubisoft\ubisoft game launcher\upc.exe"#,
              "the program of a command line, without its arguments")
        check(Starters.family(ofCommand: command) == ubisoft, "the launcher of a command line")
        check(Starters.family(ofCommand: "/Applications/Steam.app/Contents/MacOS/steam_osx") == nil, "a Mac program has none")
        check(Set(Starters.families.map(\.name)).count == Starters.families.count, "each launcher once")
        check(Starters.families.allSatisfy { $0.programs.allSatisfy { $0 == $0.lowercased() && $0.hasSuffix(".exe") } }
              && Starters.families.allSatisfy { $0.folders.allSatisfy { $0 == $0.lowercased() && $0.hasPrefix(#"\"#) && $0.hasSuffix(#"\"#) } },
              "names and folders as they're compared: lower-cased, folders between backslashes")
    }

    // MARK: Whose lines in wine.log

    /// Far Cry 3's first start, 13.12.2026: the night's lines, without paths of the player's. 08b0 is Ubisoft Connect's
    /// Chromium window, 04f4 the game.
    static let fc3 = #"""
        08b0:08b4:trace:loaddll:build_module Loaded L"C:\\Program Files (x86)\\Ubisoft\\Ubisoft Game Launcher\\UplayWebCore.exe" at 00400000: native
        04f4:04f8:trace:loaddll:build_module Loaded L"Z:\\Games\\steamapps\\common\\Far Cry 3\\bin\\farcry3_d3d11.exe" at 00400000: native
        08b0:08b4:trace:loaddll:build_module Loaded L"C:\\windows\\system32\\d3d9.dll" at 77DF0000: native
        [mvk-error] VK_ERROR_FEATURE_NOT_PRESENT: vkCreateDevice(): Requested physical device feature specified by the 5th flag
        err:   DxvkAdapter: Failed to create device
        08b0:08b4:trace:loaddll:free_modref Unloaded module L"C:\\windows\\system32\\winevulkan.dll" : builtin
        04f4:04f8:trace:loaddll:build_module Loaded L"C:\\windows\\system32\\d3d11.dll" at 6A000000: native

        """#

    static func logLines() {
        check(LogProcesses.loadedPath(Substring(fc3.split(separator: "\n")[0]))
              == #"c:\program files (x86)\ubisoft\ubisoft game launcher\uplaywebcore.exe"#, "a program's whole path, single backslashes")
        check(LogProcesses.loadedProgram(Substring(fc3.split(separator: "\n")[1])) == "farcry3_d3d11.exe", "its name, as before")
        let without = LogProcesses.withoutStarters(fc3)
        check(!without.contains("UplayWebCore") && !without.contains("DxvkAdapter") && !without.contains("winevulkan"),
              "the launcher's lines go, the error line after its own too")
        check(without.contains("farcry3_d3d11.exe") && without.contains("d3d11.dll"), "the game's lines stay")
        let plain = "err:   DxvkAdapter: Failed to create device\n"
        check(LogProcesses.withoutStarters(plain) == plain, "a log that names no process stays whole")
        // The graphics signs: never a launcher's.
        check(!GameLog.graphicsFailed(in: fc3, layer: .dxvk), "on DXVK: Ubisoft Connect's error isn't the game's graphics failing")
        check(!GameLog.direct3D9Failed(in: fc3, layer: .dxmt), "nor its Direct3D 9 on DXMT, with no programs known")
        check(!GameLog.direct3D9Failed(in: fc3, layer: .dxmt, programs: ["farcry3_d3d11.exe"]), "… nor with them")
        let fc3Game = fc3 + "04f4:04f8:trace:loaddll:build_module Loaded L\"C:\\\\windows\\\\system32\\\\d3d9.dll\" at 77DF0000: native\n"
            + "err:   DxvkAdapter: Failed to create device\n"
        check(GameLog.graphicsFailed(in: fc3Game, layer: .dxvk), "the game's own error counts on DXVK, as before")
        check(GameLog.direct3D9Failed(in: fc3Game, layer: .dxmt), "… and on DXMT")
        // Two games on DXVK in one session: the older one's error isn't the one's that has just begun.
        check(GameLog.graphicsFailed(in: fc3Game, layer: .dxvk, programs: ["FarCry3_d3d11.exe"])
              && !GameLog.graphicsFailed(in: fc3Game, layer: .dxvk, programs: ["mafia2.exe"]), "another game's error doesn't count")
        check(GameLog.graphicsFailed(in: plain, layer: .dxvk) && !GameLog.graphicsFailed(in: plain, layer: .dxmt),
              "a line of no one's counts on DXVK only, as before")
    }

    // MARK: How the start waits

    /// 13.12.2026: farcry3_d3d11.exe handed over to upc.exe and ended; UplayWebCore.exe started again about every half
    /// minute and never drew. The start waits, then gives a word – never another way.
    static func farCry3() {
        var wait = StarterWait(play: play, known: ubisoft)
        var step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 5)]), now: at(8))
        check(step == .opens(ubisoft), "upc.exe started with this Play: Ubisoft Connect has the start (\(step))")
        check(wait.holder == ubisoft, "… and holds it")
        var last = step
        var seconds = 9.0
        var webCore: pid_t = 300
        while seconds < 8 + StarterWait.quietLimit {
            if Int(seconds) % 30 == 0 { webCore += 1 }
            last = wait.look(.init(gameRuns: false, starters: [seen(201, started: 5), seen(webCore, started: seconds - 1)]), now: at(seconds))
            if last != .opens(ubisoft) { break }
            seconds += 1
        }
        check(last == .opens(ubisoft), "three minutes of the launcher with no window: still waiting (\(last) at \(seconds) s)")
        step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 5), seen(webCore, started: 100)]), now: at(8 + StarterWait.quietLimit))
        check(step == .over(.tooLong(ubisoft)), "then the wait is over: Ubisoft Connect didn't start it (\(step))")
        check(wait.programsSeen.count > 3, "its programs counted for the log: \(wait.programsSeen.count)")
        let line = StarterWait.logLine(.tooLong(ubisoft), game: "Far Cry 3", waited: 180, programs: wait.programsSeen.count)
        check(line.hasPrefix("Launcher of Far Cry 3: Ubisoft Connect runs on") && line.hasSuffix("the way stays"), "the log says so: \(line)")
        check(StarterWait.End.tooLong(ubisoft).record == "its launcher didn't start it in time"
              && !StarterWait.End.tooLong(ubisoft).record.lowercased().contains("way"), "the record names no way")

        // The game comes back: judged from here, as at any start.
        var back = StarterWait(play: play, known: ubisoft)
        _ = back.look(.init(gameRuns: false, starters: [seen(201, started: 5)]), now: at(8))
        step = back.look(.init(gameRuns: true, starters: [seen(201, started: 5)]), now: at(40))
        check(step == .gameBack, "the game's process again: back to the start's judging (\(step))")
        // The first look may find it again already.
        var quick = StarterWait(play: play, known: ubisoft)
        check(quick.look(.init(gameRuns: true, starters: []), now: at(8)) == .gameBack, "the game at the first look: judged as at any start")
        var own = StarterWait(play: play, known: nil)
        check(own.look(.init(gameRuns: true, starters: []), now: at(8)) == .notStarter,
              "a game with no launcher running again by itself: its end judged as before")
        var unnamed = StarterWait(play: play, known: nil)
        _ = unnamed.look(.init(gameRuns: false, starters: [seen(301, "EA app", started: 1)]), now: at(5))
        check(unnamed.look(.init(gameRuns: true, starters: [seen(301, "EA app", started: 1)]), now: at(30)) == .gameBack,
              "… but one a launcher had: back to the start's judging")
        // A crash report or the game's own graphics error: its end is its own.
        var failed = StarterWait(play: play, known: ubisoft, gameFailed: true)
        step = failed.look(.init(gameRuns: false, starters: [seen(201, started: 5)]), now: at(8))
        check(step == .notStarter && failed.holder == nil, "the game failed by its own lines: judged as before, launcher or not (\(step))")
    }

    /// Ubisoft Connect asks to sign in: the curtain makes way under its window, the player answers, the game starts.
    static func signIn() {
        var wait = StarterWait(play: play, known: ubisoft)
        var step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 3)]), now: at(6))
        check(step == .opens(ubisoft), "first without a window")
        step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 3), seen(202, started: 7, window: 42)]), now: at(10))
        check(step == .asks(ubisoft, window: 42, owner: 202), "the sign-in window: the launcher asks, its window and process named (\(step))")
        // The player takes their time: the quiet limit doesn't count while a window stands.
        step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 3), seen(202, started: 7, window: 42)]), now: at(10 + StarterWait.quietLimit + 60))
        check(step == .asks(ubisoft, window: 42, owner: 202), "four minutes at the sign-in: still the player's (\(step))")
        step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 3)]), now: at(300))
        check(step == .opens(ubisoft), "answered, the window went: waiting for the game again (\(step))")
        step = wait.look(.init(gameRuns: true, starters: [seen(201, started: 3)]), now: at(320))
        check(step == .gameBack, "the game starts")

        // A window that stands for half an hour: over all the same.
        var long = StarterWait(play: play, known: ubisoft)
        _ = long.look(.init(gameRuns: false, starters: [seen(201, started: 3, window: 9)]), now: at(5))
        step = long.look(.init(gameRuns: false, starters: [seen(201, started: 3, window: 9)]), now: at(5 + StarterWait.windowLimit - 1))
        check(step == .asks(ubisoft, window: 9, owner: 201), "a window for almost half an hour: still asking")
        step = long.look(.init(gameRuns: false, starters: [seen(201, started: 3, window: 9)]), now: at(5 + StarterWait.windowLimit))
        check(step == .over(.tooLong(ubisoft)), "half an hour: over (\(step))")

        // The game's own launcher left open from an earlier start shows a window: it has this start too.
        var old = StarterWait(play: play, known: ubisoft)
        step = old.look(.init(gameRuns: false, starters: [seen(150, started: -3600, window: 7)]), now: at(6))
        check(step == .asks(ubisoft, window: 7, owner: 150), "an open Ubisoft Connect asking: it has the start (\(step))")
    }

    /// Ubisoft Connect updates itself at a first start: a progress window, then it ends and starts again, then signs in.
    static func update() {
        var wait = StarterWait(play: play, known: ubisoft)
        var step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 4, window: 11)]), now: at(8))
        check(step == .asks(ubisoft, window: 11, owner: 201), "the update's window")
        for seconds in stride(from: 9.0, through: 100, by: 1) {
            step = wait.look(.init(gameRuns: false, starters: [seen(201, started: 4, window: 11)]), now: at(seconds))
        }
        check(step == .asks(ubisoft, window: 11, owner: 201), "it updates for a minute and a half")
        // It ends to start again: gone for less than goneGrace.
        for seconds in stride(from: 101.0, to: 101 + StarterWait.goneGrace - 1, by: 1) {
            step = wait.look(.init(gameRuns: false, starters: []), now: at(seconds))
            if step != .opens(ubisoft) { break }
        }
        check(step == .opens(ubisoft), "gone for a moment while it restarts: still waiting (\(step))")
        step = wait.look(.init(gameRuns: false, starters: [seen(220, started: 118)]), now: at(119))
        check(step == .opens(ubisoft), "the new Ubisoft Connect: waiting on")
        step = wait.look(.init(gameRuns: false, starters: [seen(220, started: 118, window: 12)]), now: at(125))
        check(step == .asks(ubisoft, window: 12, owner: 220), "then it asks to sign in")
        step = wait.look(.init(gameRuns: true, starters: [seen(220, started: 118)]), now: at(160))
        check(step == .gameBack, "and the game starts")
        // A quiet stretch after the restart counts from its own beginning.
        var again = StarterWait(play: play, known: ubisoft)
        _ = again.look(.init(gameRuns: false, starters: [seen(201, started: 4)]), now: at(8))
        _ = again.look(.init(gameRuns: false, starters: [seen(201, started: 4, window: 3)]), now: at(150))
        step = again.look(.init(gameRuns: false, starters: [seen(201, started: 4)]), now: at(151))
        check(step == .opens(ubisoft), "a window resets the quiet clock (\(step))")
        step = again.look(.init(gameRuns: false, starters: [seen(201, started: 4)]), now: at(151 + StarterWait.quietLimit - 1))
        check(step == .opens(ubisoft), "… which runs from the window's end")
    }

    /// The launcher closes without starting the game: after goneGrace the wait is over.
    static func starterEnds() {
        var wait = StarterWait(play: play, known: ubisoft)
        _ = wait.look(.init(gameRuns: false, starters: [seen(201, started: 2)]), now: at(6))
        _ = wait.look(.init(gameRuns: false, starters: [seen(201, started: 2)]), now: at(40))
        var step = wait.look(.init(gameRuns: false, starters: []), now: at(41))
        check(step == .opens(ubisoft), "just gone: it may be restarting")
        step = wait.look(.init(gameRuns: false, starters: []), now: at(41 + StarterWait.goneGrace - 1))
        check(step == .opens(ubisoft), "… for a while")
        step = wait.look(.init(gameRuns: false, starters: []), now: at(41 + StarterWait.goneGrace))
        check(step == .over(.starterEnded(ubisoft)), "then it has ended without the game (\(step))")
        check(StarterWait.End.starterEnded(ubisoft).starter == ubisoft, "the end names the launcher")
        // A launcher the files don't name, started by the game: the same.
        var other = StarterWait(play: play, known: nil)
        step = other.look(.init(gameRuns: false, starters: [seen(301, "EA app", started: 1)]), now: at(5))
        check(step == .opens("EA app"), "a launcher the files don't name, started with this Play, has it (\(step))")
        // Started just before Play, to the second.
        var margin = StarterWait(play: play, known: nil)
        check(margin.look(.init(gameRuns: false, starters: [seen(301, "EA app", started: -1)]), now: at(5)) == .opens("EA app"),
              "a second before Play counts as started by it")
    }

    /// A game without a launcher: nothing changes. One with a launcher that doesn't take the start: judged as before soon.
    static func withoutStarter() {
        var plain = StarterWait(play: play, known: nil)
        check(plain.look(.init(gameRuns: false, starters: []), now: at(5)) == .notStarter, "no launcher: judged as before, at once")
        var otherOpen = StarterWait(play: play, known: nil)
        check(otherOpen.look(.init(gameRuns: false, starters: [seen(400, "EA app", started: -3600, window: 5)]), now: at(5)) == .notStarter,
              "an EA app open from another game isn't this one's, window or not")
        check(StarterWait(play: play, known: nil).relevant([seen(400, "EA app", started: nil)]).isEmpty, "… nor one whose start isn't known")
        var idle = StarterWait(play: play, known: ubisoft)
        var step = idle.look(.init(gameRuns: false, starters: [seen(150, started: -3600)]), now: at(5))
        check(step == .pending, "its own launcher open from before, showing nothing yet: not decided (\(step))")
        step = idle.look(.init(gameRuns: false, starters: [seen(150, started: -3600)]), now: at(5 + StarterWait.handOverGap - 1))
        check(step == .pending, "… for a moment")
        step = idle.look(.init(gameRuns: false, starters: [seen(150, started: -3600)]), now: at(5 + StarterWait.handOverGap))
        check(step == .notStarter, "then it's the game's own end, judged as before (\(step))")
        var nothing = StarterWait(play: play, known: ubisoft)
        _ = nothing.look(.init(gameRuns: false, starters: []), now: at(5))
        check(nothing.look(.init(gameRuns: false, starters: []), now: at(5 + StarterWait.handOverGap)) == .notStarter,
              "its launcher never came: judged as before after the gap")
        check(StarterWait.handOverGap < StarterWait.goneGrace + 1 && StarterWait.quietLimit < StarterWait.windowLimit
              && StarterWait.followLimit >= 300, "the limits in their order")
    }

    // MARK: What the player sees

    static func words() {
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(StarterWait.curtainWords(.pending) == nil && StarterWait.curtainWords(.notStarter) == nil && StarterWait.curtainWords(.gameBack) == nil,
              "nothing said before the launcher has it, nor when the game is back")
        let opens = StarterWait.curtainWords(.opens(ubisoft))
        check(opens?.line == "Waiting for Ubisoft Connect …" && opens?.detail == nil, "waiting, one line as there is nothing to do: \(String(describing: opens))")
        let asks = StarterWait.curtainWords(.asks(ubisoft, window: 1, owner: 2))
        check(asks?.line == "Ubisoft Connect is asking something" && asks?.detail == "Answer in its window, then the game starts.", "asking")
        let over = StarterWait.curtainWords(.over(.starterEnded(ubisoft)))
        check(over?.line == "Ubisoft Connect closed before the game started." && over?.detail == "You'll be back in the library in a moment.", "ended")
        check(StarterWait.endLine(.tooLong(ubisoft)) == "Ubisoft Connect didn't start the game.", "too long")
        check(StarterWait.pageNote(.starterEnded(ubisoft), game: "Far Cry 3") == "Ubisoft Connect closed before Far Cry 3 started. Press Play to try again.",
              "the page's word")
        let all = [opens?.line, opens?.detail, asks?.line, asks?.detail, over?.line, StarterWait.pageNote(.tooLong(ubisoft), game: "Far Cry 3")]
            .compactMap { $0 }.joined(separator: " ").lowercased()
        check(!["dxvk", "graphics", "way", "wine", "error", "ehrlich", "honest"].contains(where: all.contains), "no technical word: \(all)")
        UserDefaults.standard.set("german", forKey: AppLanguage.storageKey)
        check(StarterWait.curtainWords(.opens(ubisoft))?.line == "Warte auf Ubisoft Connect …"
              && StarterWait.curtainWords(.opens(ubisoft))?.detail == nil, "German: waiting")
        check(StarterWait.curtainWords(.asks(ubisoft, window: 1, owner: 2))?.line == "Ubisoft Connect fragt etwas"
              && StarterWait.curtainWords(.asks(ubisoft, window: 1, owner: 2))?.detail == "Antworte in seinem Fenster, dann startet das Spiel.", "German: asking")
        check(StarterWait.endLine(.starterEnded(ubisoft)) == "Ubisoft Connect wurde beendet, bevor das Spiel gestartet ist."
              && StarterWait.endLine(.tooLong(ubisoft)) == "Ubisoft Connect hat das Spiel nicht gestartet.", "German: the end")
        check(StarterWait.pageNote(.starterEnded(ubisoft), game: "Far Cry 3") == "Ubisoft Connect wurde beendet, bevor Far Cry 3 gestartet ist. Drück noch einmal auf Spielen."
              && StarterWait.pageNote(.tooLong(ubisoft), game: "Far Cry 3") == "Ubisoft Connect hat Far Cry 3 nicht gestartet. Drück noch einmal auf Spielen.",
              "German: the page")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    // MARK: The launcher's windows

    static func window(_ owner: pid_t, number: Int, layer: Int = 0, alpha: Double = 1, size: CGSize = CGSize(width: 800, height: 600)) -> [String: Any] {
        [kCGWindowOwnerPID as String: NSNumber(value: owner), kCGWindowNumber as String: NSNumber(value: number),
         kCGWindowLayer as String: NSNumber(value: layer), kCGWindowAlpha as String: NSNumber(value: alpha),
         kCGWindowBounds as String: CGRect(origin: CGPoint(x: 100, y: 100), size: size).dictionaryRepresentation]
    }

    static func windows() {
        let list = [window(99, number: 1), window(201, number: 2, size: CGSize(width: 120, height: 40)), window(201, number: 3, alpha: 0),
                    window(201, number: 4, layer: 101), window(201, number: 5), window(202, number: 6, size: CGSize(width: 480, height: 320))]
        let found = GameProcesses.starterWindows(list, pids: [201, 202])
        check(found.map(\.number) == [5, 6] && found.map(\.owner) == [201, 202],
              "its windows to answer in, front to back: not another app's, not a sliver, not see-through, not a menu: \(found)")
        check(GameProcesses.starterWindows(list, pids: []).isEmpty, "no launcher, no window")
    }

    // MARK: Which processes are the game's

    static func processes() {
        let marker = #"\steamapps\common\Far Cry 3\"#
        let gameFolder = "/Volumes/Games/Nightforge Games/steamapps/common/Far Cry 3/bin"
        let upc = #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\upc.exe uplay://launch/46/0"#
        check(!GameProcesses.runsFrom([marker], command: upc, cwd: gameFolder),
              "Ubisoft Connect with the game's folder as its working folder isn't the game")
        check(GameProcesses.runsFrom([marker], command: #"C:\SomeTool\tool.exe"#, cwd: gameFolder), "another program there still is, as before")
        check(GameProcesses.runsFrom([marker], command: #"Z:\Games\steamapps\common\Far Cry 3\bin\farcry3_d3d11.exe"#, cwd: nil), "the game is")
        check(GameProcesses.runsFrom([marker], command: #"Z:\Games\steamapps\common\Far Cry 3\Support\uplay.exe"#, cwd: nil),
              "a program in the game's own folder is the game's, whatever its name")
        let table = [
            GameProcesses.Entry(pid: 10, parent: 1, command: upc, cwd: gameFolder),
            GameProcesses.Entry(pid: 11, parent: 1, command: #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\UplayWebCore.exe --type=renderer"#),
            GameProcesses.Entry(pid: 12, parent: 1, command: #"Z:\Games\steamapps\common\Far Cry 3\bin\farcry3_d3d11.exe"#),
            GameProcesses.Entry(pid: 13, parent: 1, command: #"C:\Program Files (x86)\Steam\steam.exe -silent"#),
            GameProcesses.Entry(pid: 14, parent: 1, command: #"C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EADesktop.exe"#),
            GameProcesses.Entry(pid: 15, parent: 12, command: #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\UplayService.exe"#),
            GameProcesses.Entry(pid: 16, parent: 1, command: #"Z:\Games\steamapps\common\Far Cry 3\Support\uplay.exe"#),
        ]
        check(Starters.processes(in: table, marker: marker) == [10: ubisoft, 11: ubisoft, 14: "EA app", 15: ubisoft],
              "the launchers' processes, not one in the game's folder: \(Starters.processes(in: table, marker: marker))")
        check(Starters.processes(in: table, marker: nil).count == 5, "without a game folder every launcher's")
        check(GameProcesses.running([marker.lowercased(): "fc3"], in: table) == ["fc3": 12], "the game runs by its own process")
        check(GameProcesses.running([marker.lowercased(): "fc3"], in: [table[0], table[1], table[3]]).isEmpty,
              "only the launcher left: the game doesn't run")
        let targets = GameProcesses.targets(windows: marker, mac: nil, in: table, me: 99)
        check(targets == [12, 16], "what ends with the game: its processes, not the launcher it started: \(targets)")
    }

    // MARK: Rockstar's launcher and the EA app (docs/ENTWURF-ROCKSTAR-EA.md)

    static let rgl = "Rockstar Games Launcher"
    static let rdr2 = #"\steamapps\common\Red Dead Redemption 2\"#
    static let rdr2Folder = #"Z:\Games\steamapps\common\Red Dead Redemption 2"#
    static let rdr2Folders = [rdr2.lowercased(): "rdr2"]

    /// An invented list of Red Dead Redemption 2's start: Steam's redirector in the game's folder, the launcher with that
    /// folder in its arguments, its service and its Chromium window.
    static func rockstarTable(game: Bool = false, launcher: Bool = true) -> [GameProcesses.Entry] {
        let cwd = "/Volumes/Games/steamapps/common/Red Dead Redemption 2"
        var table = [
            GameProcesses.Entry(pid: 30, parent: 1, command: #"C:\Program Files (x86)\Steam\steam.exe -silent"#),
            GameProcesses.Entry(pid: 31, parent: 1, command: rdr2Folder + #"\PlayRDR2.exe"#, cwd: cwd),
        ]
        if launcher {
            table += [
                GameProcesses.Entry(pid: 32, parent: 1, command: #"C:\Program Files\Rockstar Games\Launcher\Launcher.exe -skipPatcherCheck -steamAppId=1174180 -steamLocation ""#
                                    + rdr2Folder + #"\""#, cwd: cwd),
                GameProcesses.Entry(pid: 33, parent: 1, command: #"C:\Program Files\Rockstar Games\Launcher\RockstarService.exe"#),
                GameProcesses.Entry(pid: 34, parent: 1, command: #"C:\Program Files\Rockstar Games\Social Club\SocialClubHelper.exe --type=renderer"#),
            ]
        }
        if game { table.append(GameProcesses.Entry(pid: 35, parent: 1, command: rdr2Folder + #"\RDR2.exe -fromRGL -useSteam"#, cwd: cwd)) }
        return table
    }

    static func rockstar() {
        let waiting = rockstarTable(), playing = rockstarTable(game: true)
        // The start: only RDR2.exe is the game.
        check(GameProcesses.startPresence(of: "rdr2", folders: rdr2Folders, in: .fresh(waiting)) == .gone,
              "the redirector and the launcher alone: the game isn't there, the start waits for it")
        check(GameProcesses.startPresence(of: "rdr2", folders: rdr2Folders, in: .old(waiting)) == .unknown, "an old list says nothing of it")
        check(GameProcesses.startPresence(of: "rdr2", folders: rdr2Folders, in: .unavailable) == .unknown, "nor does none")
        check(GameProcesses.startPresence(of: "rdr2", folders: rdr2Folders, in: .fresh(playing)) == .running(35), "the game by its own process")
        let look = GameProcesses.startLook(marker: rdr2, folder: nil, front: 32, in: .fresh(waiting))
        check(look?.pids.isEmpty == true && look?.setup.isEmpty == true, "no window of theirs is the game's picture: \(String(describing: look?.pids))")
        check(look?.starters == [31: rgl, 32: rgl, 33: rgl, 34: rgl], "they're the launcher's: \(String(describing: look?.starters))")
        check(look?.companion == true && GameProcesses.startLook(marker: rdr2, folder: nil, front: 31, in: .fresh(waiting))?.companion == true,
              "one of them in front is still the game's side, not another app")
        check(GameProcesses.startLook(marker: rdr2, folder: nil, front: 35, in: .fresh(playing))?.pids == [35], "the game's picture is its own")
        check(Starters.processes(in: waiting, marker: rdr2) == look?.starters, "the same from the list as it is")
        // What ends a game, and what says whether one may still run, is as before: Steam counts the redirector as the game.
        check(GameProcesses.running(rdr2Folders, in: waiting) == ["rdr2": 31], "it may still run while its redirector waits")
        check(GameProcesses.presence(of: "rdr2", folders: rdr2Folders, in: .fresh(waiting)).mayBeRunning, "… so nothing starts it a second time")
        check(GameProcesses.targets(windows: rdr2, mac: nil, in: playing, me: 99).contains(31), "Quit Game ends the redirector too")

        // The whole start, a look a second: signing in, then the game.
        var wait = StarterWait(play: play, known: rgl)
        func step(_ table: [GameProcesses.Entry], window: pid_t? = nil, _ second: Double) -> StarterWait.Step {
            let table = Starters.apart(table, folders: [rdr2])
            let starters = Starters.processes(in: table, marker: rdr2).sorted { $0.key < $1.key }
                .map { seen($0.key, $0.value, started: 5, window: $0.key == window ? 900 : nil) }
            return wait.look(.init(gameRuns: GameProcesses.running(rdr2Folders, in: table)["rdr2"] != nil, starters: starters), now: at(second))
        }
        check(step(rockstarTable(launcher: false), 15) == .opens(rgl), "the redirector alone: the launcher has the start")
        check(step(waiting, 20) == .opens(rgl), "the launcher opens")
        check(step(waiting, window: 32, 30) == .asks(rgl, window: 900, owner: 32), "its sign-in: the curtain makes way")
        check(step(waiting, window: 32, 600) == .asks(rgl, window: 900, owner: 32), "ten minutes at it: still theirs")
        check(step(waiting, 610) == .opens(rgl), "signed in")
        check(step(playing, 640) == .gameBack, "the game runs: judged from here")

        // The redirector left waiting for a launcher that never comes: an end, no wait for good.
        wait = StarterWait(play: play, known: rgl)
        _ = step(rockstarTable(launcher: false), 15)
        check(step(rockstarTable(launcher: false), 15 + StarterWait.quietLimit) == .over(.tooLong(rgl)), "nothing in three minutes: a word to the player")

        // Its installers, which Steam's install script runs from the game's folder: a big window is no picture of the game's.
        let installing = [
            GameProcesses.Entry(pid: 40, parent: 1, command: rdr2Folder + #"\Redistributables\Rockstar-Games-Launcher.exe /s /t"#),
            GameProcesses.Entry(pid: 41, parent: 1, command: rdr2Folder + #"\Redistributables\Social-Club-Setup.exe /silent"#),
        ]
        let setup = GameProcesses.startLook(marker: rdr2, folder: nil, front: nil, in: .fresh(installing))
        check(setup?.pids.isEmpty == true && setup?.starters == [40: rgl, 41: rgl], "its installers are the launcher's: \(String(describing: setup))")

        // Another game's start beside a launcher left open from this one.
        let other = #"\steamapps\common\Other Game\"#
        check(Starters.apart(playing, folders: [other]) == playing, "another game's start reads the list as it is")
        check(Starters.apart(playing, folders: ["/games/other/"]) == playing && Starters.apart(playing, folders: []) == playing, "so does a Mac game's")
    }

    static func eaApp() {
        let marker = #"\steamapps\common\Some EA Game\"#
        let folder = #"Z:\Games\steamapps\common\Some EA Game"#
        let table = [
            GameProcesses.Entry(pid: 50, parent: 1, command: #"C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EADesktop.exe"#),
            GameProcesses.Entry(pid: 51, parent: 1, command: #"C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EABackgroundService.exe"#),
            GameProcesses.Entry(pid: 52, parent: 1, command: #"C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EALauncher.exe -dir ""# + folder + #"\""#),
            GameProcesses.Entry(pid: 53, parent: 1, command: folder + #"\__Installer\EAappInstaller.exe"#),
        ]
        let ea = "EA app", folders = [marker.lowercased(): "ea"]
        let look = GameProcesses.startLook(marker: marker, folder: nil, front: 50, in: .fresh(table))
        check(look?.pids.isEmpty == true && look?.starters == [50: ea, 51: ea, 52: ea, 53: ea], "all the EA app's: \(String(describing: look))")
        check(GameProcesses.startPresence(of: "ea", folders: folders, in: .fresh(table)) == .gone, "the game isn't there yet")
        let game = GameProcesses.Entry(pid: 54, parent: 1, command: folder + #"\Game.exe"#)
        check(GameProcesses.startPresence(of: "ea", folders: folders, in: .fresh(table + [game])) == .running(54), "then it is")
        let service = GameProcesses.Entry(pid: 55, parent: 1, command: folder + #"\__Installer\vc\vcredist_x64.exe"#)
        check(GameProcesses.startPresence(of: "ea", folders: folders, in: .fresh([service])) == .settingUp(55), "a redistributable beside it is Steam's setup, as before")
        // A launcher started for this Play, by its address: no process of the game's before (StarterWait).
        var wait = StarterWait(play: play, known: ea)
        check(wait.look(.init(gameRuns: false, starters: [seen(50, ea, started: 4, window: 7)]), now: at(12)) == .asks(ea, window: 7, owner: 50), "its sign-in shows")
        check(wait.look(.init(gameRuns: true, starters: [seen(50, ea, started: 4)]), now: at(60)) == .gameBack, "the game comes")
    }

    /// The curtain while no process of the game's is there.
    static func hold() {
        var hold = StarterHold(play: play, known: rgl)
        check(hold.look([seen(31, rgl, started: 1)], now: at(2)) == .holds(rgl), "the redirector waits: the curtain stays")
        check(hold.look([seen(31, rgl, started: 1), seen(32, rgl, started: 3, window: 9)], now: at(170)) == .holds(rgl), "a sign-in")
        check(hold.look([seen(31, rgl, started: 1)], now: at(170 + StarterWait.quietLimit - 1)) == .holds(rgl), "its quiet time counts from the sign-in's end")
        check(hold.look([seen(31, rgl, started: 1)], now: at(170 + StarterWait.quietLimit)) == .over, "nothing more: over")
        hold = StarterHold(play: play, known: nil)
        check(hold.look([seen(31, rgl, started: 1)], now: at(2)) == .holds(rgl), "files that name no launcher: by its start")
        check(hold.look([], now: at(5)) == .holds(rgl) && hold.look([], now: at(2 + StarterWait.goneGrace)) == .over, "gone for good: over")

        let ea = "EA app"
        hold = StarterHold(play: play, known: ea)
        check(hold.look([], now: at(1)) == .holds(ea), "Steam opened the EA app by its address: it's on its way")
        check(hold.look([seen(50, ea, started: -4000)], now: at(3)) == .holds(ea), "one open from before takes it")
        hold = StarterHold(play: play, known: ea)
        _ = hold.look([], now: at(1))
        check(hold.look([], now: at(1 + StarterWait.goneGrace)) == .over, "it never came: over")

        // The files name it, but the game ran by itself and the launcher never came: as before.
        hold = StarterHold(play: play, known: ea)
        check(hold.look([], gameSeen: true, now: at(30)) == .none, "a game that ran without the EA app and ended: nothing held")
        hold = StarterHold(play: play, known: ea)
        check(hold.look([seen(50, ea, started: 25)], gameSeen: true, now: at(30)) == .holds(ea), "it handed over to the EA app: held")

        // Every other launcher, and a game with none: as before.
        hold = StarterHold(play: play, known: ubisoft)
        check(hold.look([seen(10, started: 1, window: 3)], now: at(2)) == .none && hold.look([], now: at(3)) == .none, "Ubisoft Connect as before")
        hold = StarterHold(play: play, known: nil)
        check(hold.look([], now: at(1)) == .none, "no launcher, nothing held")
        check(hold.look([seen(50, ea, started: -4000)], now: at(2)) == .none, "nor by one left open from another game")

        // The start itself: an EA app open from before has it when the game never ran in this start.
        let open = [seen(50, ea, started: -4000)]
        var wait = StarterWait(play: play, known: ea, gameSeen: false)
        check(wait.look(.init(gameRuns: false, starters: open), now: at(12)) == .opens(ea), "no failed start while it opens the game")
        check(wait.look(.init(gameRuns: true, starters: open), now: at(50)) == .gameBack, "the game, judged from here")
        wait = StarterWait(play: play, known: ea)
        check(wait.look(.init(gameRuns: false, starters: open), now: at(12)) == .pending, "a game that ran and ended: judged as before")
        wait = StarterWait(play: play, known: ea, gameFailed: true, gameSeen: false)
        check(wait.look(.init(gameRuns: false, starters: open), now: at(12)) == .notStarter, "its own failure stays its own")
        wait = StarterWait(play: play, known: ubisoft, gameSeen: false)
        check(wait.look(.init(gameRuns: false, starters: [seen(10, started: -4000)]), now: at(12)) == .pending, "Ubisoft Connect as before")
    }

    /// The other launchers and every other game: what a start reads is the list as it is.
    static func untouched() {
        let marker = #"\steamapps\common\Stellaris\"#
        let folder = #"Z:\Games\steamapps\common\Stellaris"#
        let table = [
            GameProcesses.Entry(pid: 60, parent: 1, command: #"C:\users\player\AppData\Local\Programs\Paradox Interactive\launcher\Paradox Launcher.exe --gameDir ""# + folder + #"\""#),
            GameProcesses.Entry(pid: 61, parent: 1, command: folder + #"\dowser.exe"#),
            GameProcesses.Entry(pid: 62, parent: 1, command: #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\upc.exe -game ""# + folder + #"\""#),
            GameProcesses.Entry(pid: 63, parent: 1, command: folder + #"\Launcher.exe"#),
            GameProcesses.Entry(pid: 64, parent: 1, command: folder + #"\redist\DXSETUP.exe"#),
            GameProcesses.Entry(pid: 65, parent: 1, command: "/Applications/Steam.app/Contents/MacOS/steam_osx"),
        ]
        check(Starters.apart(table, folders: [marker]) == table, "nothing of theirs is set apart")
        let folders = [marker.lowercased(): "game"]
        check(GameProcesses.startPresence(of: "game", folders: folders, in: .fresh(table)) == GameProcesses.presence(of: "game", folders: folders, in: .fresh(table))
              && GameProcesses.startLook(marker: marker, folder: nil, front: 60, in: .fresh(table)) == GameProcesses.curtainLook(marker: marker, folder: nil, front: 60, in: .fresh(table)),
              "a start sees what it saw")
        check(Starters.families.filter(\.standsApart).map(\.name) == ["EA app", rgl], "only the two launchers looked at")
        check(Starters.families.allSatisfy { $0.inGameFolder.allSatisfy { $0 == $0.lowercased() && $0.hasSuffix(".exe") } && ($0.inGameFolder.isEmpty || $0.standsApart) },
              "their names in a game's folder as they're compared, and only where they're set apart")
        check(LogProcesses.withoutStarters(#"04f4:04f8:trace:loaddll:build_module Loaded L"Z:\\Games\\Red Dead Redemption 2\\RDR2.exe" at 0000000140000000: native"#).contains("RDR2.exe"),
              "the game's own lines in the log stay")
    }

    // MARK: The way out on the curtain

    static func wayOut() {
        UserDefaults.standard.set("english", forKey: AppLanguage.storageKey)
        check(CurtainEscape.Reason.starterOpen.atOnce, "B or Esc go back at once while a launcher has the start")
        check(!CurtainEscape.tipShows(.starterOpen, waited: 10) && CurtainEscape.tipShows(.starterOpen, waited: CurtainEscape.openAfter),
              "the bar names it after half a minute, not at once")
        check(CurtainEscape.tip(.starterOpen, pad: nil).text == "Esc takes you back to Nightforge", "what the bar says")
        UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
    }

    // MARK: Steam's log at the next Play

    static func review() {
        let app = GameID.steam(990_207)
        let ladder = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11]), profile: nil, d3dMetal: false)
        let steam = FileManager.default.temporaryDirectory.appendingPathComponent("swt-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: steam) }
        try? FileManager.default.createDirectory(at: steam.appendingPathComponent("logs"), withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let start = Date().addingTimeInterval(-300)
        let lines = [
            "[\(formatter.string(from: start.addingTimeInterval(2)))] Game process added : AppID 990207 \"C:\\game.exe\", ProcID 100, IP 0.0.0.0:0",
            "[\(formatter.string(from: start.addingTimeInterval(8)))] Game process removed: AppID 990207 \"C:\\game.exe\", ProcID 100",
        ]
        try? (lines.joined(separator: "\r\n") + "\r\n").write(to: steam.appendingPathComponent("logs/console_log.txt"), atomically: true, encoding: .utf8)
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: start)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "without a launcher a 6 s session moves on, as before")
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: start)
        LaunchHealth.handedToStarter(app, ladder)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "handed to a launcher: Steam's short session says nothing of the way")
        LaunchHealth.reset(app)
    }
}

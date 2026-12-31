// Checks SteamPriority: the decision which game puts Steam's browser on the efficiency cores and what it
// looks for (pure, per way of starting), and the script itself against a made-up ps, lsof, taskpolicy and
// sleep placed in front of the real ones. No process of the real system is touched.
import Foundation

@main
struct SteamPriorityTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func game(_ id: GameID, dir: String, mac: Bool = false, builtIn: Bool = true) -> Game {
        var game = Game(gameID: id, name: "Test", bottle: Bottle(name: "b", url: URL(fileURLWithPath: "/tmp/b"), isBuiltIn: builtIn),
                        steamRoot: URL(fileURLWithPath: "/tmp/s"), steamExeWindowsPath: "",
                        installDir: URL(fileURLWithPath: mac ? "/Games/\(dir)" : "/tmp/s/\(dir)"), sizeOnDisk: 1)
        game.installDirName = dir
        if mac { game.platform = .mac }
        return game
    }

    static func main() async {
        decision()
        script()
        if failures > 0 { print("\(failures) failed"); exit(1) }
        print("SteamPriorityTest: ok")
    }

    static func decision() {
        let win = SteamPriority.windowsHelpersForTest, mac = SteamPriority.macHelpersForTest
        // Steam's own start: as before, whichever Steam runs.
        let steamWin = game(.steam(1), dir: "Hades")
        check(SteamPriority.plan(steamWin, viaSteam: true, windowsSteamRunning: false, macSteamRunning: false)
              == .init(pattern: "\\steamapps\\common\\Hades\\", helpers: win + mac), "a Steam game under Wine: its steamapps folder, both browsers (a script takes over without putting back)")
        let steamMac = game(.steam(2), dir: "Mac Game", mac: true)
        check(SteamPriority.plan(steamMac, viaSteam: true, windowsSteamRunning: false, macSteamRunning: false)
              == .init(pattern: "/Games/Mac Game/", helpers: win + mac), "a Steam Mac game: its folder, both browsers")
        // Epic and GOG in Nightforge's environment: the folder as Wine shows it, both browsers.
        let epic = game(.epic("abc"), dir: "Hades")
        check(SteamPriority.plan(epic, viaSteam: false, windowsSteamRunning: true, macSteamRunning: false)
              == .init(pattern: "\\Epic Games\\Hades\\", helpers: win + mac), "Epic game: \\Epic Games\\<folder>\\, both browsers")
        let gog = game(.gog("1"), dir: "Hades")
        check(SteamPriority.plan(gog, viaSteam: false, windowsSteamRunning: false, macSteamRunning: true)?.pattern == "\\GOG Games\\Hades\\",
              "GOG game: \\GOG Games\\<folder>\\")
        // Mac versions of GOG and Battle.net: their folder.
        let gogMac = game(.gog("2"), dir: "Mac [Ed.] & Co", mac: true)
        check(SteamPriority.plan(gogMac, viaSteam: false, windowsSteamRunning: true, macSteamRunning: false)
              == .init(pattern: "/Games/Mac [Ed.] & Co/", helpers: win + mac), "GOG Mac game: its folder, special characters as they are")
        let bnet = game(.battlenet("hsb"), dir: "Hearthstone", mac: true)
        check(SteamPriority.plan(bnet, viaSteam: false, windowsSteamRunning: false, macSteamRunning: true)?.pattern == "/Games/Hearthstone/",
              "Battle.net Mac game: its folder")
        // Nothing to do without a Steam: no script beside the game.
        check(SteamPriority.plan(epic, viaSteam: false, windowsSteamRunning: false, macSteamRunning: false) == nil, "no Steam running: no script (Epic)")
        check(SteamPriority.plan(gogMac, viaSteam: false, windowsSteamRunning: false, macSteamRunning: false) == nil, "no Steam running: no script (GOG Mac)")
        check(SteamPriority.plan(bnet, viaSteam: false, windowsSteamRunning: false, macSteamRunning: false) == nil, "no Steam running: no script (Battle.net)")
        // The player's own bottle (CrossOver): never.
        let crossOver = game(.epic("x"), dir: "Hades", builtIn: false)
        check(SteamPriority.plan(crossOver, viaSteam: false, windowsSteamRunning: true, macSteamRunning: true) == nil, "CrossOver bottle: never")
        check(SteamPriority.plan(game(.steam(3), dir: "Hades", builtIn: false), viaSteam: true, windowsSteamRunning: true, macSteamRunning: true) == nil,
              "CrossOver bottle through Steam: never")
        // No folder, no pattern.
        check(SteamPriority.plan(game(.epic("y"), dir: ""), viaSteam: false, windowsSteamRunning: true, macSteamRunning: true) == nil, "no folder name: nothing to look for")
        // A Steam game isn't started this way.
        check(SteamPriority.plan(game(.steam(4), dir: "Hades"), viaSteam: false, windowsSteamRunning: true, macSteamRunning: true) == nil, "Steam game without Steam's start: nothing")
    }

    /// Runs the script with fake tools; returns taskpolicy's log. `before`/`after`: ps while the game runs and once it has ended.
    static func run(pattern: String, helpers: [String], before: String, after: String) -> [String] {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("steam-priority-test-\(UUID().uuidString)")
        let bin = dir.appendingPathComponent("bin")
        try? FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        func write(_ name: String, _ text: String, executable: Bool = false) {
            let url = dir.appendingPathComponent(name)
            try? text.write(to: url, atomically: true, encoding: .utf8)
            if executable { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path) }
        }
        // "@SCRIPT@": the script's own line in ps (it carries the helper names as arguments).
        let scriptPath = dir.appendingPathComponent("script.sh").path
        write("ps.now", before.replacingOccurrences(of: "@SCRIPT@", with: scriptPath))
        write("ps.after", after.replacingOccurrences(of: "@SCRIPT@", with: scriptPath))
        // Letters beyond ASCII only with a locale, as the real ps.
        let spelled = #"[ "$LC_CTYPE" = UTF-8 ] && [ -z "$LC_ALL" ] || { LC_ALL=C tr '\200-\377' '?' < "$FAKE/ps.now"; exit; }; cat"#
        write("bin/ps", "#!/bin/bash\nfor a in \"$@\"; do [ \"$a\" = -p ] && exit 1; done\n\(spelled) \"$FAKE/ps.now\"\n", executable: true)
        write("bin/lsof", "#!/bin/bash\nexit 1\n", executable: true)
        write("bin/taskpolicy", "#!/bin/bash\necho \"$@\" >> \"$FAKE/policy.log\"\n", executable: true)
        write("bin/sleep", "#!/bin/bash\n[ -f \"$FAKE/ps.after\" ] && mv \"$FAKE/ps.after\" \"$FAKE/ps.now\"\n", executable: true)
        write("script.sh", SteamPriority.scriptText, executable: true)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        // The pattern out of a file: Foundation's Process writes every "ü" of its arguments as two characters, DetachedProcess doesn't.
        write("pattern", SteamPriority.Plan(pattern: pattern, helpers: helpers).lines)
        process.arguments = ["-c", #"exec /bin/bash "$0" "$1" "$(cat "$FAKE/pattern")" "${@:2}""#, scriptPath, dir.appendingPathComponent("pid").path] + helpers
        process.environment = ["PATH": bin.path + ":/usr/bin:/bin", "FAKE": dir.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
        let log = (try? String(contentsOf: dir.appendingPathComponent("policy.log"), encoding: .utf8)) ?? ""
        return log.split(separator: "\n").map(String.init)
    }

    static func script() {
        let helper = "202 31 C:\\Program Files (x86)\\Steam\\bin\\cef\\cef.win7x64\\steamwebhelper.exe --type=gpu"
        let macHelper = "303 31 /Users/x/Library/Application Support/Steam.AppBundle/Steam/Contents/Frameworks/Steam Helper.app/Contents/MacOS/Steam Helper --type=renderer"
        let gameLine = "101 31 C:\\Program Files\\Epic Games\\Hades\\Hades.exe"
        let helpers = SteamPriority.windowsHelpersForTest + SteamPriority.macHelpersForTest
        let ended = "\(helper.replacingOccurrences(of: "202 31", with: "202 4"))\n\(macHelper.replacingOccurrences(of: "303 31", with: "303 4"))\n"
        let log = run(pattern: "\\Epic Games\\Hades\\", helpers: helpers, before: "\(gameLine)\n\(helper)\n\(macHelper)\n", after: ended)
        check(log == ["-b -p 202", "-b -p 303", "-B -p 202", "-B -p 303"], "Epic game: both browsers down while it runs, back after: \(log)")
        // The script's own line names the helpers as its arguments: it is no browser and never gets a policy.
        let own = "909 31 /bin/bash @SCRIPT@ /x/pid \\Epic Games\\Hades\\ \(helpers.joined(separator: " "))"
        let withOwn = run(pattern: "\\Epic Games\\Hades\\", helpers: helpers, before: "\(gameLine)\n\(helper)\n\(own)\n", after: "\(own)\n")
        check(!withOwn.contains { $0.hasSuffix(" 909") } && withOwn.contains("-b -p 202"), "the script itself isn't a helper: \(withOwn)")
        // Only a legendary or gogdl line names the folder, a Steam game's browser carries steamapps: no game, nothing changes.
        let noGame = "401 31 /opt/legendary launch Hades --base-path C:\\Program Files\\Epic Games\\Hades\\\n"
            + "402 31 /opt/gogdl download C:\\Program Files\\Epic Games\\Hades\\\n"
            + "403 31 C:\\Steam\\steamapps\\common\\Other\\steamwebhelper.exe\n\(helper)\n"
        let idle = run(pattern: "\\Epic Games\\Hades\\", helpers: helpers, before: noGame, after: noGame)
        check(!idle.contains { $0.hasPrefix("-b") }, "legendary and gogdl lines aren't the game: \(idle)")
        // Steam's own main process and Nightforge don't match a game's pattern.
        let steamOnly = "10 31 C:\\Program Files (x86)\\Steam\\steam.exe\n11 31 /Applications/Nightforge.app/Contents/MacOS/Nightforge\n\(helper)\n"
        let none = run(pattern: "\\Epic Games\\Hades\\", helpers: helpers, before: steamOnly, after: steamOnly)
        check(!none.contains { $0.hasPrefix("-b") }, "Steam and Nightforge aren't the game: \(none)")
        // The main process steam.exe isn't touched even while the game runs.
        let withMain = run(pattern: "\\Epic Games\\Hades\\", helpers: helpers, before: "\(gameLine)\n10 31 C:\\Program Files (x86)\\Steam\\steam.exe\n\(helper)\n", after: "10 31 steam.exe\n")
        check(!withMain.contains { $0.hasSuffix(" 10") }, "steam.exe stays: \(withMain)")
        // Mac game: its folder.
        let macGame = "501 31 /Games/Mac [Ed.] & Co/Game.app/Contents/MacOS/Game"
        let macLog = run(pattern: "/Games/Mac [Ed.] & Co/", helpers: helpers, before: "\(macGame)\n\(macHelper)\n", after: "\(macHelper.replacingOccurrences(of: "303 31", with: "303 4"))\n")
        check(macLog == ["-b -p 303", "-B -p 303"], "Mac game with special characters: \(macLog)")
        // An umlaut in the folder's name, one character or two, whichever of them the pattern has.
        for name in ["\u{DC}berraschung", "U\u{308}berraschung"] {
            for running in ["\u{DC}berraschung", "U\u{308}berraschung"] {
                let umlaut = run(pattern: "\\Epic Games\\\(name)\\", helpers: helpers,
                                 before: "101 31 Z:\\Epic Games\\\(running)\\x.exe\n\(helper)\n", after: ended)
                check(umlaut.first == "-b -p 202", "a game in a folder with an umlaut (\(name.utf8.count), \(running.utf8.count) bytes): \(umlaut)")
            }
        }
    }
}

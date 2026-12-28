// A profile's starting values for a game's own settings file (StartingValues, iniSettings with "once"): written once
// before the game's first start with Nightforge, never over what a player chose, only on the Mac they are meant
// for. The rules alone, then the whole way in folders beside the test program, then profiles/mac.json's entry for
// God of War Ragnarök against a settings file as a player left it. tests/StartingValuesTest/run.sh
import Foundation

@main
struct StartingValuesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Setting = GameProfile.IniSetting
    typealias Mac = StartingValues.Mac

    static let fm = FileManager.default
    static let work = Bundle.main.executableURL!.deletingLastPathComponent()
    static let m5Pro = Mac(chip: 5, gpuCores: 16, memoryGB: 24)
    static let fullHD = 1920 * 1080
    static let needs = Setting.MacNeeds(chip: 5, gpuCores: 16, memoryGB: 24, maxScreenPixels: fullHD)

    /// A settings file as God of War Ragnarök writes it by itself, started as on a Steam Deck: the lines that matter.
    static let asTheGameWrote = [
        "[Settings]", "Adapter=AMD Compatibility Mode", "DisplayMode=Fullscreen            ; Values: Windowed, Fullscreen",
        "WindowSize=1512 x 982", "ScalerMethod=SMS_TAA              ; Values: SMS_TAA, AMD_FSR3, INTEL_XESS",
        "ScalerQuality=Native              ; Values: Native, Quality, Balanced, Performance, UltraPerformance",
        "FrameRateLimit=0                  ; Range: 0 - 120", "PresetQuality=Low                 ; Values: Low, Medium, High, Ultra, Custom",
        "TextureQuality=Low                ; Values: Low, Medium, High, Ultra", "MaxShaderThreads=0                ; Range: 0 - 16  (0 = auto)", "",
    ].joined(separator: "\r\n")

    static func setting(values: [String: String] = ["PresetQuality": "High", "ScalerQuality": "Balanced", "FrameRateLimit": "{frameLimit}"],
                        untouched: [String: String]? = nil, mac: Setting.MacNeeds? = needs, root: String = "GameInstall") -> Setting {
        Setting(root: root, path: "settings.ini", section: "Settings", values: values, once: true, untouched: untouched, mac: mac)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        theMac()
        valuesAndFiles()
        steps()
        severalMacs()
        wholeWay()
        asBefore()
        godOfWar()
        twoOfOneName()
        afterASlowSession()
        heldTessellation()
        print(failures == 0 ? "✓ Starting values go in once, before the first start, and never over a player's choice" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func theMac() {
        for (name, chip) in [("Apple M5 Pro", 5), ("Apple M1", 1), ("Apple M4 Max", 4), ("Apple M12 Ultra", 12)] {
            check(StartingValues.chip(named: name) == chip, "\(name) is generation \(chip): \(String(describing: StartingValues.chip(named: name)))")
        }
        for name in ["Intel(R) Core(TM) i7-9750H CPU @ 2.60GHz", "Apple A18 Pro", "Apple M", "Apple Mx", "Apple M123", "M5 Pro", "Mac", ""] {
            check(StartingValues.chip(named: name) == nil, "no generation to go by: \(name)")
        }
        check(StartingValues.fits(nil, Mac(chip: nil, gpuCores: nil, memoryGB: 8)), "values meant for every Mac")
        check(StartingValues.fits(needs, m5Pro), "the Mac they were measured on")
        check(StartingValues.fits(needs, Mac(chip: 6, gpuCores: 40, memoryGB: 128)), "a larger one")
        for (mac, why) in [(Mac(chip: 4, gpuCores: 40, memoryGB: 64), "an older chip, however many cores"),
                           (Mac(chip: 5, gpuCores: 10, memoryGB: 32), "fewer graphics cores"),
                           (Mac(chip: 5, gpuCores: 16, memoryGB: 16), "less memory"),
                           (Mac(chip: nil, gpuCores: 16, memoryGB: 24), "a chip that tells no generation"),
                           (Mac(chip: 5, gpuCores: nil, memoryGB: 24), "a GPU that tells no cores")] {
            check(!StartingValues.fits(needs, mac), "not for \(why)")
        }
        check(StartingValues.fits(Setting.MacNeeds(memoryGB: 16), Mac(chip: nil, gpuCores: nil, memoryGB: 16)), "only what is named has to be met")

        // The screen as the game sees it: the size the level was measured at, or a smaller one.
        for (pixels, fits) in [(fullHD, true), (1512 * 982, true), (1280 * 720, true), (1920 * 1200, false), (2560 * 1440, false), (3840 * 2160, false),
                               (3024 * 1964, false), (0, false), (-1, false)] {
            check(StartingValues.screenFits(needs, pixels: pixels) == fits, "a screen of \(pixels) pixels \(fits ? "fits" : "is too large or none")")
        }
        check(!StartingValues.screenFits(needs, pixels: nil), "a screen that can't be told doesn't fit")
        check(StartingValues.screenFits(Setting.MacNeeds(chip: 5), pixels: nil) && StartingValues.screenFits(nil, pixels: nil)
              && StartingValues.screenFits(Setting.MacNeeds(chip: 5), pixels: 3840 * 2160), "values that name no screen go with every one")
        // Read once from the Mac the test runs on. A virtual Mac (the CI's) has no GPU of Apple's to count cores on.
        check(Mac.current.memoryGB > 0, "this Mac tells its memory: \(Mac.current)")
    }

    static func valuesAndFiles() {
        let filled = StartingValues.filled(["Limit": "{frameLimit}", "Preset": "High", "Guid": "{0A1B}", "Text": "a {b} c"], frameLimit: 60)
        check(filled == ["Limit": "60", "Preset": "High", "Guid": "{0A1B}", "Text": "a {b} c"], "the frame limit of this start goes in, the rest stays: \(String(describing: filled))")
        check(StartingValues.filled(["Limit": "{frameLimit}"], frameLimit: 0) == ["Limit": "0"], "no limit is 0")
        check(StartingValues.filled(["Limit": "{frameLimit}"], frameLimit: -3) == ["Limit": "0"], "never below it")
        for unknown in ["{screenRate}", "{framelimit}", "{}"] {
            check(StartingValues.filled(["Preset": "High", "x": unknown], frameLimit: 60) == nil, "a name this Nightforge doesn't know writes nothing at all: \(unknown)")
        }

        let text = asTheGameWrote
        check(StartingValues.value(of: "PresetQuality", section: "Settings", in: text) == "Low", "the value without the game's remark behind it")
        check(StartingValues.value(of: "WindowSize", section: "settings", in: text) == "1512 x 982", "a value with spaces, the section in any case")
        check(StartingValues.value(of: "Adapter", section: "Settings", in: text) == "AMD Compatibility Mode", "a line without a remark")
        check(StartingValues.value(of: "presetquality", section: "Settings", in: text) == nil, "a key is spelled as the game spells it")
        check(StartingValues.value(of: "PresetQuality", section: "Other", in: text) == nil, "not from another section")
        check(StartingValues.value(of: "Gone", section: "Settings", in: text) == nil, "a key that isn't there")
        let twice = "[A]\nk=1\n;k=7\n# k=8\n[B]\nk=2\n[a]\nk = 3 ; later\n"
        check(StartingValues.value(of: "k", section: "A", in: twice) == "3", "the last one counts, remarks don't: \(String(describing: StartingValues.value(of: "k", section: "A", in: twice)))")
        check(StartingValues.value(of: "k", section: "A", in: "k=1\n") == nil, "nothing before the first section")

        check(StartingValues.fresh(section: "Settings", values: ["b": "2", "a": "1"]) == "[Settings]\r\na=1\r\nb=2\r\n", "a file of the section and its values, as a Windows program writes one")
        check(StartingValues.fresh(section: "S", values: ["k": "1\r\n[Other]\r\nx=2", "]=": "3"]) == "[S]\r\nk=1[Other]x=2\r\n", "a value can't begin a line of its own")
    }

    static func steps() {
        func step(_ entry: Setting = setting(), file: String? = nil, there: Bool = false, done: Bool = false, played: Bool = false,
                  mac: Mac = m5Pro, screen: Int? = fullHD, limit: Int = 60) -> StartingValues.Step {
            StartingValues.step(for: entry, file: file, fileThere: there, done: done, playedBefore: played, mac: mac, screenPixels: screen,
                                frameLimit: limit)
        }
        let fresh = "[Settings]\r\nFrameRateLimit=60\r\nPresetQuality=High\r\nScalerQuality=Balanced\r\n"
        check(step() == .write(text: fresh, copyFirst: false), "no file before the first start: the starting values are the file: \(step())")
        check(step(limit: 120) == .write(text: fresh.replacingOccurrences(of: "=60", with: "=120"), copyFirst: false), "with the limit of this start")
        check(step(done: true) == .leave(.done), "looked at once: never again")
        check(step(file: asTheGameWrote, there: true, done: true) == .leave(.done), "whatever the file says by then")
        check(step(played: true) == .leave(.playedBefore), "a game that has started with Nightforge is the player's")
        check(step(mac: Mac(chip: 4, gpuCores: 20, memoryGB: 48)) == .leave(.mac), "a smaller Mac keeps what the game picks")
        check(step(screen: 2560 * 1440) == .leave(.screen), "so does a larger screen than the one it was measured at")
        check(step(screen: nil) == .leave(.screen), "and a screen that can't be told")
        check(step(setting(mac: nil), mac: Mac(chip: nil, gpuCores: nil, memoryGB: 8), screen: nil) != .leave(.screen)
              && step(setting(mac: nil), mac: Mac(chip: nil, gpuCores: nil, memoryGB: 8), screen: nil) != .leave(.mac), "values meant for every Mac and screen")
        check(step(setting(values: ["PresetQuality": "High", "x": "{screenRate}"])) == .leave(.unknownValue), "a value from a newer list")
        check(step(setting(values: [:])) == .leave(.nothingToSet), "nothing to set")

        // A file that is there: in doubt it is the player's.
        check(step(file: asTheGameWrote, there: true) == .leave(.fileThere), "a file that is there stays, where the profile doesn't say what the game writes")
        check(step(setting(untouched: [:]), file: asTheGameWrote, there: true) == .leave(.fileThere), "an empty list says nothing")
        check(step(file: nil, there: true) == .leave(.unreadable), "a file that can't be read")
        let untouched = ["PresetQuality": "Low", "ScalerQuality": "Native", "FrameRateLimit": "0"]
        let merged = step(setting(untouched: untouched), file: asTheGameWrote, there: true)
        if case .write(let text, let copyFirst) = merged {
            check(copyFirst, "a file that is there is copied first")
            check(StartingValues.value(of: "PresetQuality", section: "Settings", in: text) == "High"
                  && StartingValues.value(of: "ScalerQuality", section: "Settings", in: text) == "Balanced"
                  && StartingValues.value(of: "FrameRateLimit", section: "Settings", in: text) == "60", "the starting values are in: \(text)")
            check(text.contains("WindowSize=1512 x 982\r\n") && text.contains("TextureQuality=Low                ; Values: Low, Medium, High, Ultra\r\n")
                  && text.components(separatedBy: "\r\n").count == asTheGameWrote.components(separatedBy: "\r\n").count,
                  "every other line is as the game wrote it")
        } else {
            check(false, "what the game wrote and nobody changed gets the starting values: \(merged)")
        }
        let chosen = asTheGameWrote.replacingOccurrences(of: "ScalerQuality=Native ", with: "ScalerQuality=Quality")
        check(step(setting(untouched: untouched), file: chosen, there: true) == .leave(.changed), "one value the player changed, and the file is theirs")
        check(step(setting(untouched: ["PresetQuality": "Low", "Gone": "x"]), file: asTheGameWrote, there: true) == .leave(.changed), "a value the list names and the file doesn't have")
        check(step(setting(untouched: ["PresetQuality": "low"]), file: asTheGameWrote, there: true) == .leave(.changed), "spelled another way counts as changed")
        let already = "[Settings]\r\nFrameRateLimit=60\r\nPresetQuality=High\r\nScalerQuality=Balanced\r\n"
        check(step(setting(untouched: ["PresetQuality": "High"]), file: already, there: true) == .leave(.nothingToSet), "a file that says all of it already isn't written")
    }

    /// Several `once` entries for one file: steps for Macs of several sizes, the largest first.
    static func severalMacs() {
        func entry(_ preset: String, _ needs: Setting.MacNeeds?, path: String = "settings.ini") -> Setting {
            Setting(root: "GameInstall", path: path, section: "Settings", values: ["PresetQuality": preset], once: true, mac: needs)
        }
        let high = entry("High", needs), medium = entry("Medium", .init(chip: 3, gpuCores: 10, memoryGB: 16, maxScreenPixels: fullHD)),
            low = entry("Low", .init(chip: 1))
        let ladder = [high, medium, low], small = Mac(chip: 4, gpuCores: 10, memoryGB: 16), first = Mac(chip: 1, gpuCores: 8, memoryGB: 8)
        for (mac, preset) in [(m5Pro, "High"), (small, "Medium"), (first, "Low")] {
            let world = World("steps-\(preset)")
            world.start(ladder, mac: mac)
            check(world.text == "[Settings]\r\nPresetQuality=\(preset)\r\n", "\(mac) gets \(preset): \(world.text ?? "nothing")")
            for other in [m5Pro, small, first] { world.start(ladder, mac: other) }
            check(world.text == "[Settings]\r\nPresetQuality=\(preset)\r\n", "one step, once, whatever comes later")
        }
        check(StartingValues.step(among: ladder, mac: small, screenPixels: 3840 * 2160) == low, "a larger screen: the next step that is meant for it")
        check(StartingValues.step(among: [high, medium], mac: m5Pro, screenPixels: 3840 * 2160) == high
              && StartingValues.step(among: [high, medium], mac: small, screenPixels: 3840 * 2160) == medium, "none for the screen: the one for this Mac says why")
        check(StartingValues.step(among: [high, medium], mac: first, screenPixels: fullHD) == high && StartingValues.step(among: [], mac: first, screenPixels: nil) == nil,
              "none for the Mac: the first says why")
        var world = World("steps-none")
        world.start([high, medium], mac: first)
        check(world.text == nil, "no step for this Mac: nothing is written")
        world.start(ladder, mac: first)
        check(world.text == nil, "and a step from a later list doesn't come after that one look")
        world = World("steps-two-files")
        world.start([high, entry("High", needs, path: "other.ini"), medium, entry("Medium", nil, path: "other.ini")], mac: small)
        check(world.text?.contains("=Medium") == true && (try? String(contentsOf: world.game.appendingPathComponent("other.ini"), encoding: .utf8))?.contains("=Medium") == true,
              "each file has steps of its own")
        world = World("steps-played")
        world.start(ladder, playedBefore: true, mac: small)
        check(world.text == nil, "a game that was played already is the player's, on every step")
    }

    /// Tessellation held low after a minute under 15 FPS on D3DMetal (TessellationLimit), and never otherwise.
    static func heldTessellation() {
        let game = GameID.steam(999_999_927), other = GameID.steam(999_999_928), folder = work.appendingPathComponent("tessellated", isDirectory: true)
        try! fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try! Data("MZ".utf8).write(to: folder.appendingPathComponent("GoWR.exe"))
        let crawling = (try? String(contentsOfFile: "tests/StartingValuesTest/god-of-war-1227.log", encoding: .utf8)) ?? ""
        let evening = (try? String(contentsOfFile: "tests/StartingValuesTest/god-of-war-1225.log", encoding: .utf8)) ?? ""
        func held(_ name: String, held: Bool = false, _ sessions: String...) -> UserDefaults {
            let own = TestDefaults.suite("tessellation-" + name)
            for log in sessions {
                SlowPlay.recordStart(game: game, logMark: 7, limit: 60, refreshRate: 60, held: held, defaults: own)
                SlowPlay.learn(game: game, installDir: folder, defaults: own) { _ in log }
            }
            return own
        }
        let own = held("crawled", crawling)
        check(TessellationLimit.wanted(game, defaults: own) && !TessellationLimit.wanted(other, defaults: own), "a minute at 6 FPS: held from the next start on, for this game alone")
        check(PlayPermit.allows(crawled: true, defaults: own).contains(.tessellation) && !PlayPermit.allows(defaults: own).contains(.tessellation),
              "the start's permit says so, and no other's")
        let steady = crawling.replacingOccurrences(of: ": [0-9.]+ FPS", with: ": 60.0 FPS", options: .regularExpression)
        check(TessellationLimit.wanted(game, defaults: held("stays", crawling, steady, steady)), "it stays when the game keeps up: that is what it is for")
        SlowPlay.answered(game, defaults: own)
        check(TessellationLimit.wanted(game, defaults: own), "a profile's lighter settings going in don't take it away")
        // Slow, but played: 28 to 54 FPS for twenty minutes is for lighter settings (SlowPlay), not for a coarser surface.
        let slow = evening.split(separator: "\n").dropLast(2).joined(separator: "\n"), slowOnly = held("slow", slow)
        check(SlowPlay.wasSlow(game, defaults: slowOnly) && !TessellationLimit.wanted(game, defaults: slowOnly), "a slow evening above 15 FPS isn't a crawl")
        // Shaders being built: as slow on average, but single frames stand still (Hogwarts Legacy's and REANIMAL's lines, a minute of them).
        func minute(_ lines: [(fps: Double, slowest: Int)]) -> String {
            lines.map { "info:  [nightforge-d3dmetal] GoWR: \($0.fps) FPS over 10 s, frames \(Int(1000 / $0.fps)) ms on average, slowest \($0.slowest) ms" }.joined(separator: "\n")
        }
        let shaders = held("shaders", minute([(13.6, 953), (10.4, 1994), (6.9, 4433), (13.6, 953), (10.4, 1994), (13.6, 953), (13.6, 953), (13.6, 953)]))
        check(SlowPlay.wasSlow(game, defaults: shaders) && !TessellationLimit.wanted(game, defaults: shaders), "a minute of building shaders isn't the tessellation's doing")
        check(!TessellationLimit.wanted(game, defaults: held("cutscene", evening)), "nor a minute with a loading of 3.7 s in it")
        let hitches = [(6.5, 170), (6.5, 170), (6.5, 170), (6.5, 2000), (6.5, 170), (6.5, 170), (6.5, 170)]
        check(!TessellationLimit.wanted(game, defaults: held("hitch", minute(hitches))), "thirty seconds twice, a hitch between them: no minute in a row")
        check(TessellationLimit.wanted(game, defaults: held("after the shaders", minute([(6.9, 4433)] + Array(repeating: (6.5, 170), count: 5)))), "shaders first, then a minute the GPU can't keep up: it counts")
        for layer in ["dxmt", "vulkan"] {
            let elsewhere = held(layer, crawling.replacingOccurrences(of: "[nightforge-d3dmetal]", with: "[nightforge-\(layer)]"))
            check(SlowPlay.wasSlow(game, defaults: elsewhere) && !TessellationLimit.wanted(game, defaults: elsewhere), "a crawl on \(layer) says nothing about D3DMetal")
        }
        check(!TessellationLimit.wanted(game, defaults: held("hot", held: true, crawling)) && !TessellationLimit.wanted(game, defaults: held("hot-later", SlowPlay.heldNote + "\n" + crawling)),
              "nor does one on a Mac that held back")
        check(!TessellationLimit.wanted(game, defaults: held("no lines", "")), "a game with an anti-cheat writes no line, so nothing is ever learned")
        own.set(false, forKey: TessellationLimit.key)
        check(!TessellationLimit.wanted(game, defaults: own), "the way out")
        own.removeObject(forKey: TessellationLimit.key)
        TessellationLimit.forget(game, defaults: own)
        check(!TessellationLimit.wanted(game, defaults: own), "a start over takes it back")
        TessellationLimit.note(game, rate: 6, mac: Mac(chip: 1, gpuCores: 8, memoryGB: 8), defaults: own)
        check(!TessellationLimit.wanted(game, mac: m5Pro, defaults: own) && TessellationLimit.wanted(game, mac: Mac(chip: 1, gpuCores: 8, memoryGB: 8), defaults: own),
              "another Mac tries the full picture again")
        // The permit a start writes: with an anti-cheat there is none, whatever was learned.
        let file = folder.appendingPathComponent("permit")
        PlayPermit.prepare(installDir: folder, handsOff: false, allows: PlayPermit.allows(crawled: true, defaults: own), file: file)
        check((try? String(contentsOf: file, encoding: .utf8))?.hasPrefix("113\n") == true, "display, Direct, memory and tessellation, as the library's numbers say")
        PlayPermit.prepare(installDir: folder, handsOff: true, allows: PlayPermit.allows(crawled: true, defaults: own), file: file)
        check(!fm.fileExists(atPath: file.path), "an anti-cheat: no permit, so its tessellation is never touched")
    }

    /// A game folder, a place for the backups and settings of its own.
    struct World {
        let root: URL
        let defaults: UserDefaults
        var game: URL { root.appendingPathComponent("common/Some Game", isDirectory: true) }
        var file: URL { game.appendingPathComponent("settings.ini") }
        var backups: URL { root.appendingPathComponent("Backups", isDirectory: true) }
        var places: SaveTransfer.Places { SaveTransfer.Places(prefix: root.appendingPathComponent("prefix", isDirectory: true), windowsUser: "tester") }

        init(_ name: String) {
            root = work.appendingPathComponent(name, isDirectory: true)
            defaults = TestDefaults.suite(name)
            try! fm.createDirectory(at: game, withIntermediateDirectories: true)
        }

        var text: String? { try? String(contentsOf: file, encoding: .utf8) }

        @discardableResult
        func start(_ settings: [Setting], playedBefore: Bool = false, slow: Bool = false, mac: Mac = m5Pro, screen: Int? = fullHD, limit: Int = 60,
                   key: String = "steam.1") -> Bool {
            Engine.applyIniSettings(settings, installDir: game, game: key, name: "Some Game: Deluxe", playedBefore: playedBefore, slow: slow, frameLimit: limit,
                                    screenPixels: screen, mac: mac, places: places, defaults: defaults, backups: backups)
        }

        var everything: [String] { (fm.subpaths(atPath: root.path) ?? []).filter { !$0.hasPrefix("prefix") }.sorted() }
    }

    /// What a profile knows to help, once a session was too slow (SlowPlay, IniSetting.whenSlow).
    static func afterASlowSession() {
        // God of War Ragnarök on the TV, 25.12.2026, 00:20 to 01:22, the lines as they stood in wine.log: held for 39 minutes,
        // then the fight against Thor, and a cutscene at about 6 FPS at the very end.
        let log = (try? String(contentsOfFile: "tests/StartingValuesTest/god-of-war-1225.log", encoding: .utf8)) ?? ""
        let evening = FramePacing.rates(in: log, programs: ["GoWR.exe"])
        check(evening.count == 60 && evening.prefix(39).allSatisfy { $0 > 58 } && evening.last.map { Int($0 * 10) } == 108, "the evening reads: \(evening.count) minutes")
        check(SlowPlay.slowFrom(rates: evening, limit: 60) == 42, "slow from its third slow minute on, 01:04: \(String(describing: SlowPlay.slowFrom(rates: evening, limit: 60)))")
        check(SlowPlay.slowFrom(rates: Array(evening.prefix(41)), limit: 60) == nil, "had it ended at 01:03, nothing: that long a cutscene or a loading may be")
        check(SlowPlay.slowFrom(rates: Array(evening.dropFirst(39)), limit: 60) == 3, "the fight alone, picked up again the next evening")
        check(SlowPlay.slowFrom(rates: Array(evening.prefix(39)) + [10.2], limit: 60) == nil, "the cutscene alone, a single minute: not by this rule, but it crawls (below)")
        check(SlowPlay.slowFrom(rates: Array(repeating: 60, count: 20) + [31] + Array(repeating: 60, count: 20) + [44] + Array(repeating: 60, count: 20) + [38], limit: 60) == nil,
              "three slow minutes spread over an hour are loading, not the game")
        check(SlowPlay.slowFrom(rates: Array(repeating: 55, count: 40), limit: 60) == nil, "a little under it: FramePacing's matter")
        check(SlowPlay.slowFrom(rates: Array(evening.prefix(59)), limit: 30) == nil && SlowPlay.slowFrom(rates: evening, limit: 0) == nil && SlowPlay.slowFrom(rates: [], limit: 60) == nil,
              "over the limit, without one, nothing played")
        // The same scene two days later, 27.12.2026: at 6 to 7 FPS from the moment the save was loaded, 60 again after the player had
        // gone from "Ultra" to "High". All of it within the log's first two minutes, where a line stands for ten seconds.
        let second = (try? String(contentsOfFile: "tests/StartingValuesTest/god-of-war-1227.log", encoding: .utf8)) ?? ""
        let crawl = SlowPlay.crawled(in: second, programs: ["GoWR.exe"])
        check(SlowPlay.slowFrom(rates: FramePacing.rates(in: second, programs: ["GoWR.exe"]), limit: 60) == nil && crawl.map { Int($0) } == 6,
              "a minute at 6 FPS is enough: \(String(describing: crawl))")
        check(SlowPlay.crawled(in: log, programs: ["GoWR.exe"]).map { Int($0) } == 10, "so is the cutscene of 25.12.")
        check(SlowPlay.crawled(in: second, programs: ["Other.exe"]) == nil, "another program's lines don't count")
        func tens(_ rates: [Double], slowest: Int = 150) -> String {
            rates.map { "info:  [nightforge-d3dmetal] GoWR: \($0) FPS over 10 s, frames 16.7 ms on average, slowest \(slowest) ms" }.joined(separator: "\n")
        }
        check(SlowPlay.crawled(in: tens([6, 6, 6, 6, 60, 6, 6, 6, 6]), programs: ["GoWR.exe"]) == nil, "forty seconds twice, 60 between them: no minute in a row")
        check(SlowPlay.crawled(in: tens([20, 20, 20, 20, 20, 20, 20]), programs: ["GoWR.exe"]) == nil, "20 FPS is the three minutes' matter")
        check(SlowPlay.crawled(in: tens([1, 1, 1, 1, 1, 1, 1], slowest: 9000), programs: ["GoWR.exe"]) == nil, "a loading that hardly draws anything isn't play")
        check(SlowPlay.crawled(in: tens([1, 1, 1, 1, 1, 1, 1], slowest: 1000), programs: ["GoWR.exe"]) == nil, "nor a game behind another window, a picture a second")
        check(SlowPlay.slowFrom(rates: [60, 1, 1, 1, 1, 60], limit: 60) == nil, "nor whole minutes of that")
        check(SlowPlay.slowFrom(rates: [60, 6, 6, 6, 60], limit: 60) != nil, "6 FPS is still play")
        // The limit stays where it was: more than half the evening held it, and 60 Hz has nothing between 60 and 30.
        let television = FramePacing.State(context: FramePacing.Context(refreshRate: 60, upscaling: true, graphics: .d3dmetal, highPower: true), ranWith: 60)
        check(FramePacing.next(television, rates: evening, standard: 60).limit == nil, "the evening doesn't halve the game to 30")

        let game = GameID.steam(999_999_925), folder = work.appendingPathComponent("slow-game", isDirectory: true)
        try! fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try! Data("MZ".utf8).write(to: folder.appendingPathComponent("Slow.exe"))
        let lines = log.replacingOccurrences(of: "] GoWR: ", with: "] Slow: ")
        func session(_ name: String, held: Bool = false, limit: Int = 60, refreshRate: Int = 60, log: String) -> Bool {
            let own = TestDefaults.suite(name)
            SlowPlay.recordStart(game: game, logMark: 7, limit: limit, refreshRate: refreshRate, held: held, defaults: own)
            SlowPlay.learn(game: game, installDir: folder, defaults: own) { $0 == 7 ? log : "" }
            let slow = SlowPlay.wasSlow(game, defaults: own)
            SlowPlay.learn(game: game, installDir: folder, defaults: own) { _ in check(false, "a session is read once"); return "" }
            return slow
        }
        check(session("slow-read", log: lines), "read from the log at the next start")
        check(!session("slow-other", log: lines.replacingOccurrences(of: "] Slow:", with: "] Other:")), "another game's lines say nothing")
        let crawling = second.replacingOccurrences(of: "] GoWR: ", with: "] Slow: ")
        check(session("slow-crawl", log: crawling), "one minute at 6 FPS, read at the next start")
        check(!session("slow-crawl-hot", log: SlowPlay.heldNote + "\n" + crawling), "not on a Mac that held back before")
        check(!session("slow-held", held: true, log: lines), "a Mac that was held back from the start says nothing about the game")
        // 120 FPS chosen, and played on a TV that shows 60: a steady 60 is all there is to see. And it is enough on any screen: a
        // limit of 60 becomes 75, 72 or 100 on some, and a game held to 60 by its own menu isn't slow there (final audit, C6).
        let steady = lines.replacingOccurrences(of: ": [0-9.]+ FPS", with: ": 60.0 FPS", options: .regularExpression)
        check(!session("slow-tv", limit: 120, log: steady) && !session("slow-tv-59", limit: 120, refreshRate: 59, log: steady),
              "a game that gives the screen every frame it can show isn't slow, whatever limit was chosen")
        for rate in [72, 75, 100, 120, 144] {
            check(!session("slow-screen-\(rate)", limit: rate, refreshRate: rate, log: steady), "60 held at \(rate) Hz isn't slow")
            check(session("slow-fight-\(rate)", limit: rate, refreshRate: rate, log: lines), "the fight against Thor is, at \(rate) Hz too")
        }
        let film = lines.replacingOccurrences(of: ": [0-9.]+ FPS", with: ": 48.0 FPS", options: .regularExpression)
        check(session("slow-tv-fight", limit: 120, log: lines) && !session("slow-48", limit: 60, refreshRate: 48, log: film), "one that falls behind the TV is slow, one that fills a 48 Hz screen isn't")
        check(session("slow-unknown", limit: 60, refreshRate: 0, log: lines), "a screen without a rate: the limit alone counts")
        // Nothing is drawn while Nightforge's overlay holds the game, and the minute counts on: 58.3 FPS stood in God of War's log
        // on 25.12.2026 for 1.6 s of it.
        func minute(_ drawn: Double, stopped: Double, fps: Double = 60) -> String {
            String(format: "info:  [nightforge-d3dmetal] Slow: %.1f FPS over %.0f s, frames 16.7 ms on average, slowest %.0f ms",
                   fps * drawn / (drawn + stopped), drawn + stopped, max(stopped * 1000, 17))
        }
        func played(_ stops: [Int: String]) -> String { (0..<30).map { stops[$0] ?? minute(60, stopped: 0) }.joined(separator: "\n") }
        check(!session("slow-paused", log: played([10: minute(48, stopped: 12), 12: minute(40, stopped: 20), 15: minute(5, stopped: 1800), 16: minute(30, stopped: 30)])),
              "a game paused four times in ten minutes isn't slow")
        check(session("slow-and-paused", log: played([10: minute(52, stopped: 8, fps: 40), 12: minute(57, stopped: 3, fps: 40), 15: minute(51, stopped: 9, fps: 40)])),
              "one that runs at 40 between its pauses is")
        // The scenes a game is slow in are the ones that heat the Mac up: what came before the heat counts, what came after doesn't.
        let all = lines.split(separator: "\n").map(String.init), hot = "info:  [nightforge] " + SlowPlay.heldNote
        func hotAfter(_ count: Int) -> String { (all.prefix(count) + [hot] + all.dropFirst(count)).joined(separator: "\n") }
        check(all.count == 71 && session("slow-hot-late", log: hotAfter(60)) && !session("slow-hot-early", log: hotAfter(45)),
              "hot at 01:12, after ten slow minutes: slow; hot before the first: nothing said")

        let twice = TestDefaults.suite("slow-twice")
        for (log, slow, message) in [(lines, true, "slow"), ("", true, "a start that never got to a steady minute says nothing"),
                                     (all.prefix(16).joined(separator: "\n"), true, "nor does a short look at the menu, which any game holds"),
                                     (lines.replacingOccurrences(of: ": [0-9.]+ FPS", with: ": 60.0 FPS", options: .regularExpression), false, "and one that kept up takes it back"),
                                     (lines, true, "slow again")] {
            SlowPlay.recordStart(game: game, logMark: 7, limit: 60, refreshRate: 60, held: false, defaults: twice)
            SlowPlay.learn(game: game, installDir: folder, defaults: twice) { _ in log }
            check(SlowPlay.wasSlow(game, defaults: twice) == slow, message)
        }
        SlowPlay.answered(game, defaults: twice)
        check(!SlowPlay.wasSlow(game, defaults: twice), "lighter settings went in: only another slow session brings more")

        var remedy = setting(values: ["ScalerQuality": "Performance"], untouched: ["ScalerQuality": "Native"])
        remedy.whenSlow = true
        let world = World("remedy")
        world.start([remedy], playedBefore: true, slow: true)
        check(!fm.fileExists(atPath: world.file.path), "no file, nothing to make lighter")
        let later = World("remedy-later")
        try! asTheGameWrote.write(to: later.file, atomically: true, encoding: .utf8)
        later.start([remedy], playedBefore: false)
        later.start([remedy], playedBefore: true)
        check(later.text == asTheGameWrote, "a game that keeps up stays as it is, and that isn't its one look")
        later.start([setting(), remedy], playedBefore: true, slow: true)
        check(later.text.map { StartingValues.value(of: "ScalerQuality", section: "Settings", in: $0) } == "Performance"
              && later.text.map { StartingValues.value(of: "PresetQuality", section: "Settings", in: $0) } == "Low", "after a slow session the remedy goes in, and only that")
        check((try? fm.contentsOfDirectory(atPath: later.backups.path))?.count == 1, "the file from before is in Backups")
        try! asTheGameWrote.write(to: later.file, atomically: true, encoding: .utf8)
        later.start([remedy], playedBefore: true, slow: true)
        check(later.text == asTheGameWrote, "the player took it back: it doesn't come again")
        let own = World("remedy-own")
        let chosen = asTheGameWrote.replacingOccurrences(of: "ScalerQuality=Native ", with: "ScalerQuality=Quality")
        try! chosen.write(to: own.file, atomically: true, encoding: .utf8)
        own.start([remedy], playedBefore: true, slow: true)
        check(own.text == chosen, "what the player chose stays, slow or not")
        // Back at what the game wrote, the remedy comes after the next slow session: looking alone doesn't use it up.
        try! asTheGameWrote.write(to: own.file, atomically: true, encoding: .utf8)
        check(own.start([remedy], playedBefore: true, slow: true) && own.text != asTheGameWrote, "a look that wrote nothing isn't the one time")

        // Steps: the starting values, then a step lighter after each slow session, one at a time, and none over a player's choice.
        func step(_ from: String, _ to: String) -> Setting {
            var step = setting(values: ["PresetQuality": to], untouched: ["PresetQuality": from])
            step.whenSlow = true
            return step
        }
        let ladder = [setting(values: ["PresetQuality": "High"]), step("High", "Medium"), step("Medium", "Low")]
        func level(_ world: World) -> String? { world.text.flatMap { StartingValues.value(of: "PresetQuality", section: "Settings", in: $0) } }
        let stairs = World("remedy-steps")
        check(!stairs.start(ladder) && level(stairs) == "High", "the first start: the starting values")
        for (slow, goes, expected) in [(false, false, "High"), (true, true, "Medium"), (false, false, "Medium"), (true, true, "Low"), (true, false, "Low")] {
            check(stairs.start(ladder, playedBefore: true, slow: slow) == goes && level(stairs) == expected, "slow \(slow): \(expected), not \(level(stairs) ?? "nothing")")
        }
        let picked = World("remedy-steps-own")
        picked.start(ladder)
        picked.start(ladder, playedBefore: true, slow: true)
        try! picked.text!.replacingOccurrences(of: "=Medium", with: "=Ultra").write(to: picked.file, atomically: true, encoding: .utf8)
        check(!picked.start(ladder, playedBefore: true, slow: true) && level(picked) == "Ultra", "between two steps the player picked Ultra: it stays")

        remedy.untouched = nil
        check(StartingValues.step(for: remedy, file: asTheGameWrote, fileThere: true, done: false, playedBefore: true, slow: true, mac: m5Pro,
                                  screenPixels: fullHD, frameLimit: 60) == .leave(.fileThere), "a remedy that doesn't say what the game wrote does nothing")
    }

    static func wholeWay() {
        let fresh = "[Settings]\r\nFrameRateLimit=60\r\nPresetQuality=High\r\nScalerQuality=Balanced\r\n"

        // The first start: no file yet.
        var world = World("first")
        world.start([setting()])
        check(world.text == fresh, "before the first start the starting values are written: \(String(describing: world.text))")
        check(!fm.fileExists(atPath: world.backups.path), "nothing was there to copy")
        // The game writes its whole file, the player picks another level: nothing comes back.
        let players = asTheGameWrote.replacingOccurrences(of: "PresetQuality=Low ", with: "PresetQuality=Ultra")
        try! players.write(to: world.file, atomically: true, encoding: .utf8)
        world.start([setting(untouched: ["PresetQuality": "Ultra"])], playedBefore: true)
        world.start([setting()])
        check(world.text == players, "at later starts the file is the player's")
        try! fm.removeItem(at: world.file)
        world.start([setting()])
        check(!fm.fileExists(atPath: world.file.path), "even where the player took the file away")
        world.start([setting()], key: "steam.2")
        check(world.text == fresh, "another game has its own first start")

        // A game played before this Nightforge knew starting values.
        world = World("played")
        world.start([setting()], playedBefore: true)
        check(!fm.fileExists(atPath: world.file.path), "a game that has started before gets none")
        world.start([setting()], playedBefore: false)
        check(!fm.fileExists(atPath: world.file.path), "and that look was its one")

        // A file that is there, and the profile doesn't say what the game writes.
        world = World("there")
        try! asTheGameWrote.write(to: world.file, atomically: true, encoding: .utf8)
        let before = try! Data(contentsOf: world.file)
        world.start([setting()])
        check((try? Data(contentsOf: world.file)) == before, "a file that is there isn't touched, byte for byte")
        check(world.everything == ["common", "common/Some Game", "common/Some Game/settings.ini"], "and nothing is put beside it: \(world.everything)")

        // … and the profile does: the file is copied, then gets the values.
        world = World("untouched")
        try! asTheGameWrote.write(to: world.file, atomically: true, encoding: .utf8)
        world.start([setting(untouched: ["PresetQuality": "Low", "ScalerQuality": "Native"])])
        check(world.text.map { StartingValues.value(of: "PresetQuality", section: "Settings", in: $0) } == "High", "what the game wrote and nobody changed gets the values")
        let copies = (try? fm.contentsOfDirectory(atPath: world.backups.path)) ?? []
        check(copies.count == 1 && copies[0].hasPrefix("Some Game Deluxe-settings-") && CloudSaveBackup.isStamp(String(copies[0].dropFirst("Some Game Deluxe-settings-".count))),
              "the file from before is in Backups, by game and time: \(copies)")
        check((try? Data(contentsOf: world.backups.appendingPathComponent(copies.first ?? "x").appendingPathComponent("settings.ini"))) == Data(asTheGameWrote.utf8),
              "as it was")

        // … and the player changed something.
        world = World("changed")
        let chosen = asTheGameWrote.replacingOccurrences(of: "ScalerQuality=Native ", with: "ScalerQuality=Quality")
        try! chosen.write(to: world.file, atomically: true, encoding: .utf8)
        world.start([setting(untouched: ["PresetQuality": "Low", "ScalerQuality": "Native"])])
        check(world.text == chosen && !fm.fileExists(atPath: world.backups.path), "one value changed, and nothing is written or copied")

        // A smaller Mac, now and for good.
        world = World("small")
        world.start([setting()], mac: Mac(chip: 5, gpuCores: 10, memoryGB: 16))
        world.start([setting()], mac: m5Pro)
        check(!fm.fileExists(atPath: world.file.path), "a smaller Mac keeps what the game picks, and the look isn't repeated")
        world = World("large")
        world.start([setting()], screen: 3840 * 2160)
        world.start([setting()], screen: fullHD)
        check(!fm.fileExists(atPath: world.file.path), "a larger screen at the first start: the same")

        // Never through a link, never out of the game's folder, never onto a folder.
        world = World("link")
        let elsewhere = world.root.appendingPathComponent("elsewhere.ini")
        try! "mine".write(to: elsewhere, atomically: true, encoding: .utf8)
        try! fm.createSymbolicLink(at: world.file, withDestinationURL: elsewhere)
        world.start([setting(untouched: ["PresetQuality": "Low"])])
        check((try? String(contentsOf: elsewhere, encoding: .utf8)) == "mine" && (try? fm.destinationOfSymbolicLink(atPath: world.file.path)) != nil,
              "a link at the file's place isn't written through")
        world = World("nowhere")
        try! fm.createSymbolicLink(at: world.file, withDestinationURL: world.root.appendingPathComponent("gone.ini"))
        world.start([setting()])
        check(!fm.fileExists(atPath: world.root.appendingPathComponent("gone.ini").path), "nor one that leads nowhere")
        world = World("outside")
        world.start([Setting(root: "GameInstall", path: "../../escape.ini", section: "Settings", values: ["a": "b"], once: true)])
        check(!fm.fileExists(atPath: world.root.appendingPathComponent("escape.ini").path) && world.everything == ["common", "common/Some Game"],
              "a path can't leave the game's folder: \(world.everything)")
        world = World("folder")
        try! fm.createDirectory(at: world.file, withIntermediateDirectories: true)
        world.start([setting()])
        check(world.everything == ["common", "common/Some Game", "common/Some Game/settings.ini"], "a folder of that name stays a folder: \(world.everything)")

        // No game to note the look under: it would come again at every start.
        world = World("nameless")
        world.start([setting()], key: "")
        check(!fm.fileExists(atPath: world.file.path), "without a game to note it under nothing is written")

        // The caller that doesn't say whether the game has started: nothing.
        world = World("unsaid")
        Engine.applyIniSettings([setting()], installDir: world.game, game: "steam.1", screenPixels: fullHD, mac: m5Pro, places: world.places,
                                defaults: world.defaults, backups: world.backups)
        check(!fm.fileExists(atPath: world.file.path), "not said whether it has started: counts as started")
    }

    /// Final audit, B7: two files of one name in two folders, written in the same second. Each is copied first, under a name of its own.
    static func twoOfOneName() {
        let world = World("two of one name"), now = Date()
        var copies: [String: String] = [:]
        for folder in ["A", "B"] {
            let file = world.game.appendingPathComponent(folder + "/Engine.ini")
            try! fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try! "[S]\nk=\(folder)\nj=\(folder)\n".write(to: file, atomically: true, encoding: .utf8)
            for key in ["k", "j"] {
                let entry = Setting(root: "GameInstall", path: folder + "/Engine.ini", section: "S", values: [key: "new"], once: true,
                                    untouched: [key: folder], mac: needs)
                StartingValues.apply(entry, file: file, game: "steam.\(folder)\(key)", name: "Two", playedBefore: false, frameLimit: 60, mac: m5Pro,
                                     screenPixels: fullHD, defaults: world.defaults, backups: world.backups, now: now)
            }
            check((try? String(contentsOf: file, encoding: .utf8)) == "[S]\nk=new\nj=new\n", "both values are in \(folder)'s file")
        }
        let place = StartingValues.backupFolder(game: "Two", now: now, backups: world.backups)
        for name in (try? fm.contentsOfDirectory(atPath: place.path)) ?? [] { copies[name] = try? String(contentsOf: place.appendingPathComponent(name), encoding: .utf8) }
        check(copies == ["Engine.ini": "[S]\nk=A\nj=A\n", "Engine 2.ini": "[S]\nk=B\nj=B\n"], "one copy of each file, from before its first value: \(copies)")
    }

    /// Entries set at every start go on as before, and Nightforge up to 0.3.7 passes the game's folder over.
    static func asBefore() {
        let world = World("before")
        let always = Setting(root: "GameInstall", path: "engine.ini", section: "Video", values: ["windowed": "n"])
        // As 0.3.0 to 0.3.7 call it: no game folder named, so the root leads nowhere.
        Engine.applyIniSettings([always, setting()], places: world.places)
        check(world.everything == ["common", "common/Some Game"], "without the game's folder the root GameInstall writes nothing, once or not: \(world.everything)")
        world.start([always], playedBefore: true)
        let ini = world.game.appendingPathComponent("engine.ini")
        check((try? String(contentsOf: ini, encoding: .utf8)) == "[Video]\nwindowed=n\n", "an entry for every start is set in the game's folder now")
        try! "[Video]\nwindowed=y\n".write(to: ini, atomically: true, encoding: .utf8)
        world.start([always], playedBefore: true)
        check((try? String(contentsOf: ini, encoding: .utf8)) == "[Video]\nwindowed=n\n", "at every start, as it says")
        // A list from before: no "once", nothing new to read.
        let old = try? JSONDecoder().decode([Setting].self, from: Data(#"[{"root": "WinAppDataLocal", "path": "a.ini", "section": "S", "values": {"k": "v"}}]"#.utf8))
        check(old == [Setting(root: "WinAppDataLocal", path: "a.ini", section: "S", values: ["k": "v"])], "an entry as it always was")
        let wrong = try? JSONDecoder().decode([Setting].self, from: Data(#"[{"root": "GameInstall", "path": "a.ini", "section": "S", "values": {"k": "v"}, "once": "yes"}]"#.utf8))
        check(wrong == nil, "a \"once\" that is no yes or no drops the entries: none is written at every start by mistake")
    }

    /// profiles/mac.json's entry, as the list hands it to the app.
    static func godOfWar() {
        let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "profiles/mac.json"
        guard let document = try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as? [String: Any],
              let games = document["games"] as? [String: Any], let entry = games["2322010"],
              let data = try? JSONSerialization.data(withJSONObject: entry), let profile = try? JSONDecoder().decode(GameProfile.self, from: data),
              let settings = profile.iniSettings, settings.count > 1
        else {
            check(false, "profiles/mac.json has God of War Ragnarök's starting values, and the app reads them")
            return
        }
        let entrySetting = settings[0]
        check(entrySetting.once == true && entrySetting.root.lowercased() == "gameinstall" && entrySetting.path == "settings.ini" && entrySetting.section == "Settings",
              "starting values for settings.ini in the game's folder")
        check(entrySetting.mac == needs, "for the Mac it was measured on and larger, at the screen size it was measured at: \(String(describing: entrySetting.mac))")
        check(Compatibility.chips(in: profile.note) == ["M5 Pro"], "the note names the Mac it was tested on")
        check(ProfileOrigin.testDay(in: profile.note) != nil && profile.note?.contains("0.4.0") == true, "the day, and the version the game runs from")

        // What the game allows, from the remarks in its own file.
        let allowed: [String: [String]] = [
            "ScalerMethod": ["SMS_TAA", "AMD_FSR3", "INTEL_XESS"], "ScalerQuality": ["Native", "Quality", "Balanced", "Performance", "UltraPerformance"],
            "PresetQuality": ["Low", "Medium", "High", "Ultra", "Custom"],
        ]
        let levels = ["TextureQuality", "ModelQuality", "LightingQuality", "AnsioQuality", "ShadowQuality", "ReflectionQuality", "AtmosphereQuality",
                      "OcclusionQuality", "TesselationQuality"]
        for (key, value) in entrySetting.values {
            check((allowed[key] ?? (levels.contains(key) ? ["Low", "Medium", "High", "Ultra"] : [])).contains(value), "a value the game knows: \(key)=\(value)")
        }
        check(Set(levels).isSubset(of: entrySetting.values.keys), "every level is named: the game may not take them from the preset")
        // What the game writes by itself, read on 24.12.2026 after a start without a settings file.
        var itsOwn = ["PresetQuality": "Low", "ScalerMethod": "SMS_TAA", "ScalerQuality": "Native", "DynamicScalingMode": "Off", "FrameRateLimit": "0"]
        for level in levels { itsOwn[level] = "Low" }
        check(entrySetting.untouched == itsOwn, "a file that is there counts as untouched only with all of the game's own values: \(String(describing: entrySetting.untouched))")
        // Written once it would stay what the first start had: 30 on battery, 60 on a screen that shows 120 later.
        check(entrySetting.values["FrameRateLimit"] == nil, "no limit in the game's own file: Nightforge holds every start to its own")

        // Before the first start on an M5 Pro.
        var world = World("gow-first")
        world.start(settings, limit: 60)
        let written = world.text ?? ""
        // The file a start writes, byte for byte: the one to show by hand that the game takes a file of these lines alone
        // (docs/ENTWURF-GRAFIKSTUFE.md, section 4).
        let expected = ["[Settings]", "AnsioQuality=Ultra", "AtmosphereQuality=Ultra", "LightingQuality=Ultra", "ModelQuality=Ultra",
                        "OcclusionQuality=Ultra", "PresetQuality=Custom", "ReflectionQuality=Ultra", "ScalerMethod=SMS_TAA", "ScalerQuality=Balanced",
                        "ShadowQuality=Ultra", "TesselationQuality=Low", "TextureQuality=Ultra", ""].joined(separator: "\r\n")
        check(written == expected && written.utf8.count == 284, "the file as it is written: \(written)")
        check(StartingValues.value(of: "PresetQuality", section: "Settings", in: written) == "Custom"
              && StartingValues.value(of: "TesselationQuality", section: "Settings", in: written) == "Low"
              && StartingValues.value(of: "ScalerQuality", section: "Settings", in: written) == "Balanced", "tessellation Low, or it falls to 7 FPS (27.12.2026); the single levels count with Custom only")

        // A settings file as a player left it (the values of 24.12.2026, every one chosen by hand): never changed.
        world = World("gow-players")
        let players = [
            "[Settings]", "Adapter=AMD Compatibility Mode", "Monitor=0                         ; Range: 0 - 0",
            "DisplayMode=Fullscreen            ; Values: Windowed, Fullscreen", "ScalerMethod=AMD_FSR3             ; Values: SMS_TAA, AMD_FSR3, INTEL_XESS",
            "ScalerQuality=Performance         ; Values: Native, Quality, Balanced, Performance, UltraPerformance",
            "FrameRateLimit=60                 ; Range: 0 - 120", "PresetQuality=Ultra               ; Values: Low, Medium, High, Ultra, Custom",
            "LightingQuality=Low               ; Values: Low, Medium, High, Ultra", "",
        ].joined(separator: "\r\n")
        try! players.write(to: world.file, atomically: true, encoding: .utf8)
        let before = try! Data(contentsOf: world.file)
        world.start(settings, playedBefore: true)
        world.start(settings, playedBefore: false, key: "steam.other")  // even if Nightforge had forgotten every start
        check((try? Data(contentsOf: world.file)) == before && !fm.fileExists(atPath: world.backups.path), "the player's file is the same, byte for byte, and nothing is copied")

        // The settings file the game wrote by itself (24.12.2026, a start without one), nobody changed it, and the game has
        // not started with Nightforge: it gets the starting values, the file from before goes to Backups.
        let own = [
            "[Settings]", "Adapter=AMD Compatibility Mode", "Monitor=0                         ; Range: 0 - 0",
            "DisplayMode=Fullscreen            ; Values: Windowed, Fullscreen", "WindowPosition=0, -33", "WindowSize=1512 x 982",
            "WindowMaximized=Off               ; Values: Off, On", "Vsync=1                           ; Values: Off, 1, 1/2, 1/3, 1/4",
            "AspectRatio=Auto                  ; Values: Auto, 16:9, 16:10, 17:9, 21:9, 21.5:9, 32:9",
            "ScalerMethod=SMS_TAA              ; Values: SMS_TAA, AMD_FSR3, INTEL_XESS",
            "ScalerQuality=Native              ; Values: Native, Quality, Balanced, Performance, UltraPerformance",
            "DynamicScalingMode=Off            ; Values: Off, FPS_30, FPS_40, FPS_60, FPS_120",
            "LatencyReductionMode=Off          ; Values: Off, reflex, reflex_boost", "FrameRateLimit=0                  ; Range: 0 - 120",
            "FrameGen=Off                      ; Values: Off, AMD_FSR_FG", "PresetQuality=Low                 ; Values: Low, Medium, High, Ultra, Custom",
            "TextureQuality=Low                ; Values: Low, Medium, High, Ultra", "ModelQuality=Low                  ; Values: Low, Medium, High, Ultra",
            "LightingQuality=Low               ; Values: Low, Medium, High, Ultra", "AnsioQuality=Low                  ; Values: Low, Medium, High, Ultra",
            "ShadowQuality=Low                 ; Values: Low, Medium, High, Ultra", "ReflectionQuality=Low             ; Values: Low, Medium, High, Ultra",
            "AtmosphereQuality=Low             ; Values: Low, Medium, High, Ultra", "OcclusionQuality=Low              ; Values: Low, Medium, High, Ultra",
            "TesselationQuality=Low            ; Values: Low, Medium, High, Ultra", "MaxShaderThreads=0                ; Range: 0 - 16  (0 = auto)",
            "NVIDIAStreamlineLog=Off           ; Values: Off, Default, Verbose", "NVIDIAStreamlineOTAUpdates=On     ; Values: Off, On", "",
        ].joined(separator: "\r\n")
        check(own.utf8.count == 1749, "the file as the game wrote it: \(own.utf8.count) bytes")
        world = World("gow-own")
        try! own.write(to: world.file, atomically: true, encoding: .utf8)
        world.start(settings, limit: 60)
        let merged = world.text ?? ""
        for (key, value) in entrySetting.values {
            check(StartingValues.value(of: key, section: "Settings", in: merged) == value, "set in the game's own file: \(key)")
        }
        let others = own.components(separatedBy: "\r\n").filter { line in !entrySetting.values.keys.contains { line.hasPrefix($0 + "=") } }
        let lines = merged.components(separatedBy: "\r\n")
        check(others.count == 17 && lines.contains { $0.hasPrefix("FrameRateLimit=0 ") } && others.allSatisfy { lines.contains($0) } && lines.count == 29, "every other line is as the game wrote it: \(merged)")
        let copies = (try? fm.contentsOfDirectory(atPath: world.backups.path)) ?? []
        check(copies.count == 1 && (try? Data(contentsOf: world.backups.appendingPathComponent(copies.first ?? "x").appendingPathComponent("settings.ini"))) == Data(own.utf8),
              "the file from before is in Backups, as it was: \(copies)")
        world.start(settings, limit: 120)
        check(world.text == merged, "and that was its one time")
        // One level the player changed, and the file is theirs.
        world = World("gow-own-changed")
        let one = own.replacingOccurrences(of: "ShadowQuality=Low ", with: "ShadowQuality=High")
        try! one.write(to: world.file, atomically: true, encoding: .utf8)
        world.start(settings)
        check(one != own && world.text == one && !fm.fileExists(atPath: world.backups.path), "one level changed: nothing is written or copied")
        // Untouched, but the game has started with Nightforge: the player has seen it and left it so.
        world = World("gow-own-played")
        try! own.write(to: world.file, atomically: true, encoding: .utf8)
        world.start(settings, playedBefore: true)
        check(world.text == own && !fm.fileExists(atPath: world.backups.path), "untouched after a start with Nightforge: it stays")

        // The steps below the measured one, by the Macs there are. All of them are estimated, and say so.
        check(entrySetting.estimated == nil && settings.dropFirst().allSatisfy { $0.estimated == true }, "one step is measured, the others are marked as estimated")
        let order = ["Low", "Medium", "High", "Ultra"], scaling = ["Performance", "Balanced", "Quality", "Native"]
        func rank(_ step: Setting, _ key: String) -> Int { (key == "ScalerQuality" ? scaling : order).firstIndex(of: step.values[key] ?? "") ?? -1 }
        for (above, below) in zip(settings, settings.dropFirst()) {
            check(below.path == entrySetting.path && below.section == entrySetting.section && below.root == entrySetting.root && below.once == true
                  && below.untouched == itsOwn && below.values.keys == entrySetting.values.keys && below.mac?.maxScreenPixels == fullHD,
                  "a step for the same file, with the same care")
            for key in levels + ["ScalerQuality"] {
                check(rank(below, key) >= 0 && rank(below, key) <= rank(above, key), "a lighter step never sets \(key) higher than the one before it")
            }
            check(below.values["TesselationQuality"] == "Low" && below.values["PresetQuality"] == "Custom", "tessellation is Low in every step")
            if (below.mac?.gpuCores ?? 0) >= 30 {
                check(below.values == entrySetting.values, "a large GPU of an older generation: the measured values")
            } else {
                check(below.values["ScalerQuality"] == "Performance", "the resolution goes first: every step for a smaller Mac has it lower")
            }
            if (below.mac?.memoryGB ?? 0) <= 16 { check(rank(below, "TextureQuality") <= 1, "16 GB or less: the textures come down, too") }
        }
        for (name, mac, light, textures) in [
            ("M5 Max", Mac(chip: 5, gpuCores: 40, memoryGB: 48), "Ultra", "Ultra"), ("M4 Max", Mac(chip: 4, gpuCores: 40, memoryGB: 48), "Ultra", "Ultra"),
            ("M3 Max", Mac(chip: 3, gpuCores: 30, memoryGB: 36), "Ultra", "Ultra"), ("M4 Pro", Mac(chip: 4, gpuCores: 20, memoryGB: 24), "Ultra", "Ultra"),
            ("M1 Max", Mac(chip: 1, gpuCores: 32, memoryGB: 32), "Ultra", "Ultra"), ("M3 Pro", Mac(chip: 3, gpuCores: 18, memoryGB: 18), "Medium", "High"),
            ("M1 Pro", Mac(chip: 1, gpuCores: 14, memoryGB: 16), "Medium", "Medium"), ("M2 Pro", Mac(chip: 2, gpuCores: 19, memoryGB: 32), "Medium", "Medium"),
            ("M5", Mac(chip: 5, gpuCores: 10, memoryGB: 32), "Low", "Medium"), ("M4 with 8 cores", Mac(chip: 4, gpuCores: 8, memoryGB: 16), "Low", "Low"),
            ("M1", Mac(chip: 1, gpuCores: 7, memoryGB: 8), "Low", "Low"),
        ] {
            world = World("gow-step-" + name)
            world.start(settings, mac: mac)
            let text = world.text ?? ""
            check(StartingValues.value(of: "LightingQuality", section: "Settings", in: text) == light && StartingValues.value(of: "TextureQuality", section: "Settings", in: text) == textures
                  && StartingValues.value(of: "ScalerQuality", section: "Settings", in: text) == (["M5 Max", "M4 Max", "M3 Max"].contains(name) ? "Balanced" : "Performance"), "\(name): \(text)")
            world.start(settings, mac: m5Pro)
            check(world.text == text, "\(name): and that was its one time, on a larger Mac later, too")
        }
        // A Mac that doesn't tell what it is keeps what the game picks.
        for (index, mac) in [Mac(chip: nil, gpuCores: nil, memoryGB: 64), Mac(chip: 5, gpuCores: nil, memoryGB: 64)].enumerated() {
            world = World("gow-small-\(index)")
            world.start(settings, mac: mac)
            check(!fm.fileExists(atPath: world.file.path), "nothing is written on \(mac)")
        }
        // The MacBook's own screen in points is smaller than the one measured, a 1440p or 4K screen isn't.
        world = World("gow-macbook")
        world.start(settings, screen: 1512 * 982)
        check(world.text == written, "the same on the MacBook's own screen")
        for (index, screen) in [2560 * 1440, 3840 * 2160, 3024 * 1964].enumerated() {
            world = World("gow-large-\(index)")
            world.start(settings, screen: screen)
            check(!fm.fileExists(atPath: world.file.path), "nothing is written at \(screen) pixels")
        }
    }
}

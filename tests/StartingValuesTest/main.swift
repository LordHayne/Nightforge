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
        wholeWay()
        asBefore()
        godOfWar()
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

        func start(_ settings: [Setting], playedBefore: Bool = false, mac: Mac = m5Pro, screen: Int? = fullHD, limit: Int = 60, key: String = "steam.1") {
            Engine.applyIniSettings(settings, installDir: game, game: key, name: "Some Game: Deluxe", playedBefore: playedBefore, frameLimit: limit,
                                    screenPixels: screen, mac: mac, places: places, defaults: defaults, backups: backups)
        }

        var everything: [String] { (fm.subpaths(atPath: root.path) ?? []).filter { !$0.hasPrefix("prefix") }.sorted() }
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
              let settings = profile.iniSettings, settings.count == 1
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
        for (key, value) in entrySetting.values where key != "FrameRateLimit" {
            check((allowed[key] ?? (levels.contains(key) ? ["Low", "Medium", "High", "Ultra"] : [])).contains(value), "a value the game knows: \(key)=\(value)")
        }
        check(Set(levels).isSubset(of: entrySetting.values.keys), "every level is named: the game may not take them from the preset")
        // What the game writes by itself, read on 24.12.2026 after a start without a settings file.
        var itsOwn = ["PresetQuality": "Low", "ScalerMethod": "SMS_TAA", "ScalerQuality": "Native", "DynamicScalingMode": "Off", "FrameRateLimit": "0"]
        for level in levels { itsOwn[level] = "Low" }
        check(entrySetting.untouched == itsOwn, "a file that is there counts as untouched only with all of the game's own values: \(String(describing: entrySetting.untouched))")
        check(entrySetting.values["FrameRateLimit"] == StartingValues.frameLimit, "the limit is the one Nightforge holds the game to")

        // Before the first start on an M5 Pro.
        var world = World("gow-first")
        world.start(settings, limit: 60)
        let written = world.text ?? ""
        // The file a start writes, byte for byte: the one to show by hand that the game takes a file of these lines alone
        // (docs/ENTWURF-GRAFIKSTUFE.md, section 4).
        let expected = ["[Settings]", "AnsioQuality=High", "AtmosphereQuality=High", "FrameRateLimit=60", "LightingQuality=High", "ModelQuality=High",
                        "OcclusionQuality=High", "PresetQuality=High", "ReflectionQuality=High", "ScalerMethod=AMD_FSR3", "ScalerQuality=Performance",
                        "ShadowQuality=High", "TesselationQuality=High", "TextureQuality=High", ""].joined(separator: "\r\n")
        check(written == expected && written.utf8.count == 298, "the file as it is written at a limit of 60: \(written)")
        check(StartingValues.value(of: "PresetQuality", section: "Settings", in: written) == "High"
              && StartingValues.value(of: "ScalerMethod", section: "Settings", in: written) == "AMD_FSR3"
              && StartingValues.value(of: "ScalerQuality", section: "Settings", in: written) == "Performance"
              && StartingValues.value(of: "FrameRateLimit", section: "Settings", in: written) == "60", "High, FSR 3 Performance, the screen's limit")
        // Nightforge's own limit at 120 Hz is 60 too, and the game takes 0 to 120.
        for rate in [50, 60, 75, 100, 120, 144, 165, 240] {
            let limit = GameOptions.standardFrameLimit(rate, lowPower: false)
            check((0...120).contains(limit), "the limit at \(rate) Hz is one the game takes: \(limit)")
        }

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
            check(StartingValues.value(of: key, section: "Settings", in: merged) == (key == "FrameRateLimit" ? "60" : value), "set in the game's own file: \(key)")
        }
        let others = own.components(separatedBy: "\r\n").filter { line in !entrySetting.values.keys.contains { line.hasPrefix($0 + "=") } }
        let lines = merged.components(separatedBy: "\r\n")
        check(others.count == 16 && others.allSatisfy { lines.contains($0) } && lines.count == 29, "every other line is as the game wrote it: \(merged)")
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

        // Every other Mac keeps what the game picks.
        for (index, mac) in [Mac(chip: 5, gpuCores: 10, memoryGB: 32), Mac(chip: 4, gpuCores: 40, memoryGB: 128), Mac(chip: 5, gpuCores: 16, memoryGB: 16),
                             Mac(chip: nil, gpuCores: nil, memoryGB: 64)].enumerated() {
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

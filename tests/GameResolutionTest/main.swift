// Checks how Nightforge fits a Unity or Unreal game's remembered resolution to the screen it plays on,
// with a Wine registry file and GameUserSettings.ini files as fixtures: tests/GameResolutionTest/run.sh
import Foundation

@main
struct GameResolutionTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let fixtures = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

    static func fixture(_ name: String) -> String {
        (try? String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8)) ?? ""
    }

    static func main() {
        screens()
        registry()
        unity()
        unityUmlaut()
        unityFirstStart()
        unityWindow()
        unityCourses()
        unreal()
        screenKeys()
        screenCourses()
        ownFormat()
        folders()
        if failures == 0 { print("✓ GameResolution: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }

    typealias Size = GameResolution.Size
    static let tv = Size(width: 1920, height: 1080)
    static let macBook = Size(width: 1512, height: 982)

    /// What Wine shows a game: points without Retina mode, pixels with it.
    static func screens() {
        let retinaScreen = (points: macBook, pixels: Size(width: 3024, height: 1964))
        check(GameResolution.wineSize(points: retinaScreen.points, pixels: retinaScreen.pixels, retina: false) == macBook,
              "MacBook without Retina mode: 1512×982, as Unity games stored it")
        check(GameResolution.wineSize(points: retinaScreen.points, pixels: retinaScreen.pixels, retina: true) == Size(width: 3024, height: 1964),
              "MacBook with Retina mode: its pixels")
        check(GameResolution.wineSize(points: tv, pixels: tv, retina: false) == tv, "a 1080p TV: 1920×1080")
        check(GameResolution.wineSize(points: tv, pixels: tv, retina: true) == tv, "a 1080p TV has no Retina pixels")
        check(GameResolution.wineSize(points: tv, pixels: Size(width: 3840, height: 2160), retina: true) == Size(width: 3840, height: 2160),
              "a 4K TV looking like 1080p, with Retina mode: 3840×2160")
    }

    /// Reading user.reg: the right key, its DWORDs only, Wine's escapes.
    static func registry() {
        let reg = fixture("user.reg")
        check(!reg.isEmpty, "user.reg fixture is there")
        let overcooked = GameResolution.dwordValues(inRegistry: reg, key: #"Software\Team17\Overcooked2"#)
        check(overcooked.count == 8, "Overcooked 2: its 8 DWORDs, not the hex values (\(overcooked.count))")
        check(overcooked["Screenmanager Resolution Width_h182942802"] == 1512, "Overcooked 2 remembers 1512 wide")
        check(overcooked["Screenmanager Resolution Height_h2627697771"] == 945, "Overcooked 2 remembers 945 high")
        check(overcooked["Screenmanager Fullscreen mode_h3630240806"] == 1, "Overcooked 2 is set to a full-screen window")
        check(GameResolution.dwordValues(inRegistry: reg, key: #"software\team17\overcooked2"#) == overcooked,
              "registry keys ignore case")
        check(GameResolution.dwordValues(inRegistry: reg, key: #"Software\Team17"#).isEmpty, "a parent key has its own values")
        check(GameResolution.dwordValues(inRegistry: reg, key: #"Software\Team17\Overcooked2\Telemetry"#).count == 1,
              "a subkey's values stay its own")
        check(GameResolution.dwordValues(inRegistry: reg, key: #"Software\Nobody\Nothing"#).isEmpty, "a missing key: nothing")
        let escaped = GameResolution.dwordValues(inRegistry: reg, key: "Software\\Studio [X]\\Caf\u{e9}")
        check(escaped == [#"Quoted "name"_h1"#: 42], "Wine's escapes in keys and names (\(escaped))")
    }

    /// Eidos-Montréal's and Crystal Dynamics' registry keys (Guardians of the Galaxy, 9.11.2026).
    static func screenKeys() {
        let reg = """
        [Software\\\\Eidos Montreal\\\\Guardians of the Galaxy] 1794249171
        #time=1dd7078ba34661a
        "Adapter"=dword:00000000
        "ExclusiveFullscreen"=dword:00000000
        "Fullscreen"=dword:00000000
        "FullscreenHeight"=dword:000002d0
        "FullscreenWidth"=dword:00000500

        [Software\\\\Crystal Dynamics\\\\Rise of the Tomb Raider\\\\Graphics] 1794249171
        "FullScreen"=dword:00000001
        "FullscreenWidth"=dword:00000780
        "FullscreenHeight"=dword:00000438

        [Software\\\\Eidos Montreal\\\\Guardians of the Galaxy\\\\Stats] 1
        "Played"=dword:00000001

        [Software\\\\Other\\\\Guardians of the Galaxy] 1
        "Fullscreen"=dword:00000000
        "FullscreenWidth"=dword:00000500

        """
        check(GameResolution.screenKeys(inRegistry: reg, gameName: "Marvel's Guardians of the Galaxy") == [#"Software\Eidos Montreal\Guardians of the Galaxy"#],
              "the game's key by its title, not its other keys nor another publisher's: \(GameResolution.screenKeys(inRegistry: reg, gameName: "Marvel's Guardians of the Galaxy"))")
        check(GameResolution.screenKeys(inRegistry: reg, gameName: "Rise of the Tomb Raider") == [#"Software\Crystal Dynamics\Rise of the Tomb Raider\Graphics"#],
              "a key further down")
        check(GameResolution.screenKeys(inRegistry: reg, gameName: "Hogwarts Legacy").isEmpty, "another game: none")
        check(GameResolution.screenKeys(inRegistry: reg, gameName: "").isEmpty, "no name: none")

        let guardians = GameResolution.dwordValues(inRegistry: reg, key: #"Software\Eidos Montreal\Guardians of the Galaxy"#)
        typealias Known = GameResolution.ScreenKnown
        func plan(_ values: [String: UInt32], _ size: Size, _ known: Known?) -> [String: UInt32] {
            GameResolution.screenPlan(values, size: size, known: known).changes
        }
        let full: [String: UInt32] = ["Fullscreen": 1, "FullscreenWidth": 1512, "FullscreenHeight": 982]
        check(plan(guardians, macBook, nil) == full, "the game's own first window becomes full screen, at the screen's size")
        check(plan(guardians, macBook, .waiting) == full, "a window after a start without a picture is the game's (22.12.2026)")
        check(plan(guardians, macBook, .seen).isEmpty, "a window after a picture is the player's")
        check(GameResolution.screenPlan(guardians, size: macBook, known: .seen).next == .seen, "and stays the player's, whatever the next start does")
        let onScreen = guardians.merging(full) { _, new in new }
        check(plan(onScreen, macBook, .waiting) == full, "no picture yet: written again, the file may lag behind the wineserver")
        check(plan(onScreen, macBook, .seen).isEmpty, "full screen at the screen's size after a picture: nothing to do")
        check(GameResolution.screenPlan(onScreen, size: macBook, known: .seen).next == .waiting, "each start in full screen waits for its picture")
        check(plan(guardians, macBook, .before) == full, "an older Nightforge's note: the game's own window becomes full screen once")
        let picked = guardians.merging(["FullscreenWidth": 1600, "FullscreenHeight": 900]) { _, new in new }
        check(plan(picked, macBook, .before).isEmpty && GameResolution.screenPlan(picked, size: macBook, known: .before).next == .seen,
              "an older note and a window of another size: the player's, from now on for good")
        let raider = GameResolution.dwordValues(inRegistry: reg, key: #"Software\Crystal Dynamics\Rise of the Tomb Raider\Graphics"#)
        check(plan(raider, tv, .seen).isEmpty, "full screen at the TV's size: nothing to do")
        check(plan(raider, macBook, .seen) == ["FullscreenWidth": 1512, "FullscreenHeight": 982],
              "full screen at another size: the screen's, the names as the game has them")
        check(plan(raider, macBook, .waiting) == ["FullScreen": 1, "FullscreenWidth": 1512, "FullscreenHeight": 982], "written again under the game's names")
        check(plan(["Adapter": 0], macBook, nil).isEmpty && plan(["Adapter": 0], macBook, .waiting).isEmpty, "no screen in the key: nothing")
        check(GameResolution.screenPlan(["Adapter": 0], size: macBook, known: nil).next == nil, "nor a note")

        // In the test's own folder, which run.sh removes: a named domain stays in ~/Library/Preferences for good (23.11.2026).
        let defaults = TestDefaults.suite("screen-keys")
        let epic = GameID(key: "epic.Calluna")!, steam = GameID(key: "steam.1088850")!, longer = GameID(key: "epic.CallunaTwo")!
        let mark = GameResolution.screenMark(epic, key: #"Software\Eidos Montreal\X"#)
        check(mark == #"epic.Calluna|software\eidos montreal\x"#, "the note's name, as the older ones have it: \(mark)")
        check(GameResolution.screenKnown(mark, defaults) == nil, "nothing known yet")
        GameResolution.screenSeen(epic, defaults)
        check(GameResolution.screenKnown(mark, defaults) == nil, "a picture of a game without such a key leaves no note")
        defaults.set([mark], forKey: "resolutionScreenKeysFitted")
        check(GameResolution.screenKnown(mark, defaults) == .before, "an older Nightforge's note")
        let others = [steam, longer].map { GameResolution.screenMark($0, key: "k") }
        for each in [mark] + others { GameResolution.noteScreen(each, .waiting, defaults) }
        check(GameResolution.screenKnown(mark, defaults) == .waiting, "the new note goes before the older one")
        GameResolution.screenSeen(epic, defaults)
        check(GameResolution.screenKnown(mark, defaults) == .seen, "its picture came")
        check(others.allSatisfy { GameResolution.screenKnown($0, defaults) == .waiting }, "the other games still wait for theirs")
        GameResolution.noteScreen(mark, nil, defaults)
        check(GameResolution.screenKnown(mark, defaults) == .seen, "nothing to note changes nothing")
    }

    /// Every course of starts, however long (each state they lead to is walked once): a start fails and puts the game's own window back, or shows its picture and
    /// the player leaves, picks a window or picks full screen; the registry's file has caught up by the next start or
    /// not. A game that shows its picture is in a window only when the player's last word was a window.
    static func screenCourses() {
        enum Step: CaseIterable { case failsResetting, fails, plays, picksOwnSize, picksWindow, picksFull }
        typealias Values = [String: UInt32]
        func screen(_ mode: UInt32, _ width: UInt32, _ height: UInt32) -> Values {
            ["Fullscreen": mode, "FullscreenWidth": width, "FullscreenHeight": height]
        }
        let own = screen(0, 1280, 720), picked = screen(0, 1600, 900), full = screen(1, 1512, 982)
        struct World: Hashable {
            var registry: Values, file: Values
            var known: GameResolution.ScreenKnown?
            var wantsWindow = false
        }
        var walked: Set<World> = [], open: [(world: World, course: [String])] = [
            (World(registry: own, file: own, known: nil), ["new"]),
            (World(registry: own, file: own, known: .before), ["older note, the game's window"]),
            (World(registry: full, file: full, known: .before), ["older note, full screen"]),
            (World(registry: picked, file: picked, known: .before, wantsWindow: true), ["older note, the player's window"])
        ]
        var wrong: [String] = [], steps = 0
        while !open.isEmpty {
            let (world, course) = open.removeFirst()
            guard walked.insert(world).inserted else { continue }
            for step in Step.allCases {
                for lags in [false, true] {
                    var next = world
                    // Left out: the player changes window or full screen, and less than half a minute later a start fails.
                    // The file doesn't have the change yet, and nothing tells. After a start without a picture it may lag.
                    if step == .fails || step == .failsResetting, world.known != .waiting,
                       world.file["Fullscreen"] != world.registry["Fullscreen"] { continue }
                    steps += 1
                    let plan = GameResolution.screenPlan(next.file, size: macBook, known: next.known)
                    next.registry.merge(plan.changes) { _, new in new }
                    next.known = plan.next
                    let window = next.registry["Fullscreen"] == 0, name = course + ["\(step)\(lags ? ", file lags" : "")"]
                    switch step {
                    case .fails: break
                    case .failsResetting: next.registry = own
                    default:
                        if window != next.wantsWindow { wrong.append(name.joined(separator: " → ")); continue }
                        if !window, next.registry != full { wrong.append("size: " + name.joined(separator: " → ")); continue }
                        if next.known == .waiting { next.known = .seen }
                        // The wineserver saves every half minute: what was written before a start that got to its picture is
                        // on disk when it ends (a look shorter than that, then a start that fails, isn't told apart); what the
                        // player picked last may not be.
                        next.file = next.registry
                        if step == .picksOwnSize { (next.registry, next.wantsWindow) = (own, true) }
                        if step == .picksWindow { (next.registry, next.wantsWindow) = (picked, true) }
                        if step == .picksFull { (next.registry, next.wantsWindow) = (full, false) }
                    }
                    if !lags { next.file = next.registry }
                    open.append((next, name))
                }
            }
        }
        check(wrong.isEmpty, "\(wrong.count) courses end in the wrong screen, the shortest: \(wrong.min { $0.count < $1.count } ?? "")")
        check(walked.count > 15 && steps > 150, "the courses were walked: \(walked.count) states, \(steps) starts")
    }

    static func unity() {
        let reg = fixture("user.reg")
        func values(_ key: String) -> [String: UInt32] { GameResolution.dwordValues(inRegistry: reg, key: key) }

        // Overcooked 2, first played on the MacBook, now on the TV.
        let overcooked = values(#"Software\Team17\Overcooked2"#)
        let changes = GameResolution.unityChanges(overcooked, size: tv)
        check(changes == ["Screenmanager Resolution Width_h182942802": 1920,
                          "Screenmanager Resolution Height_h2627697771": 1080,
                          "Screenmanager Resolution Use Native_h1405027254": 1],
              "Overcooked 2 on the TV: 1920×1080 and the screen's own size, Defaults untouched (\(changes))")
        check(GameResolution.unitySize(overcooked) == Size(width: 1512, height: 945), "the size it remembered, for the log")
        check(GameResolution.registryImport(key: #"Software\Team17\Overcooked2"#, values: changes) == """
            [HKEY_CURRENT_USER\\Software\\Team17\\Overcooked2]
            "Screenmanager Resolution Height_h2627697771"=dword:00000438
            "Screenmanager Resolution Use Native_h1405027254"=dword:00000001
            "Screenmanager Resolution Width_h182942802"=dword:00000780
            """, "the .reg section for regedit")
        var applied = overcooked
        applied.merge(changes) { _, new in new }
        check(GameResolution.unityChanges(applied, size: tv).isEmpty, "once fitted, the next start changes nothing")
        check(GameResolution.unityChanges(applied, size: macBook).count == 2, "back on the MacBook: width and height again")

        // The player's own choices of a window stay.
        for (mode, fits) in [(0, true), (1, true), (2, false), (3, false)] as [(UInt32, Bool)] {
            var game = overcooked
            game["Screenmanager Fullscreen mode_h3630240806"] = mode
            check(GameResolution.unityChanges(game, size: tv).isEmpty != fits, "Unity full-screen mode \(mode): \(fits ? "fitted" : "left alone")")
        }
        check(GameResolution.unityChanges(values(#"Software\Some Studio\Windowed Game"#), size: tv).isEmpty, "a windowed game stays a window")

        // Native already: only what differs.
        let minutes = values(#"Software\Flanne\MinutesTillDawn"#)
        check(GameResolution.unityChanges(minutes, size: macBook).isEmpty, "a game at the MacBook's size on the MacBook: nothing to do")
        check(Set(GameResolution.unityChanges(minutes, size: tv).keys) == ["Screenmanager Resolution Width_h182942802",
                                                                         "Screenmanager Resolution Height_h2627697771"],
              "Use Native already on: only width and height")

        // Unity before 2018: "Is Fullscreen mode", no Use Native.
        let door = values(#"Software\Saucisson\Hold the door!"#)
        check(GameResolution.unityChanges(door, size: tv) == ["Screenmanager Resolution Width_h182942802": 1920,
                                                               "Screenmanager Resolution Height_h2627697771": 1080],
              "old Unity in full screen: width and height, nothing invented")
        var doorWindow = door
        doorWindow["Screenmanager Is Fullscreen mode_h3981298716"] = 0
        check(GameResolution.unityChanges(doorWindow, size: tv).isEmpty, "old Unity in a window stays")

        check(GameResolution.unityChanges(["Screenmanager Resolution Width_h182942802": 1512], size: tv).isEmpty,
              "no full-screen mode stored: nothing to go by")
        check(GameResolution.unityChanges(overcooked, size: Size(width: 0, height: 0)).isEmpty, "no screen size: nothing")

        // Names and keys.
        check(GameResolution.unityBase("Screenmanager Resolution Width_h182942802") == "Screenmanager Resolution Width", "hash goes")
        check(GameResolution.unityBase("Screenmanager Fullscreen mode Default_h401710285") == "Screenmanager Fullscreen mode Default",
              "a Default stays a Default")
        check(GameResolution.unityBase("Screenmanager Resolution Width") == "Screenmanager Resolution Width", "no hash, the name")
        check(GameResolution.unityBase("high_hscore") == "high_hscore", "no number behind _h, the name")
        check(GameResolution.unityKey(appInfo: "Team17\nOvercooked2") == #"Software\Team17\Overcooked2"#, "app.info names the key")
        check(GameResolution.unityKey(appInfo: "Saucisson\r\nHold the door!\r\n") == #"Software\Saucisson\Hold the door!"#,
              "Windows line ends, spaces and ! in names")
        check(GameResolution.unityKey(appInfo: "Team17") == nil, "only a company: no key")
        check(GameResolution.unityKey(appInfo: "Microsoft\nGame") == nil, "Microsoft's part of the registry stays closed")
        check(GameResolution.unityKey(appInfo: "Wine\nMac Driver") == nil, "Wine's settings stay closed")
        check(GameResolution.unityKey(appInfo: "Studio]\nGame") == nil, "a bracket would break the .reg file")
        check(GameResolution.unityKey(appInfo: "Studio\nGa\u{1}me") == nil && GameResolution.unityKey(appInfo: "Studio\nGame\\Run") == nil,
              "nor a control character or a backslash")
    }

    /// Röki: a letter beyond ASCII in the name. Found in Wine's registry as Wine writes it, and set there again as itself.
    static func unityUmlaut() {
        let key = GameResolution.unityKey(appInfo: "Polygon Treehouse\nR\u{f6}ki")
        check(key == "Software\\Polygon Treehouse\\R\u{f6}ki", "an umlaut in the title: \(key ?? "no key")")
        let reg = """
        [Software\\\\Polygon Treehouse\\\\R\\xf6ki] 1794249171
        "Screenmanager Fullscreen mode_h3630240806"=dword:00000001
        "Screenmanager Resolution Height_h2627697771"=dword:000003b1
        "Screenmanager Resolution Width_h182942802"=dword:000005e8

        """
        let changes = GameResolution.unityChanges(GameResolution.dwordValues(inRegistry: reg, key: key ?? "-"), size: tv)
        check(changes == ["Screenmanager Resolution Width_h182942802": 1920, "Screenmanager Resolution Height_h2627697771": 1080],
              "its remembered 1512 × 945 becomes the TV's size (\(changes))")
        let file = Engine.registryFile(GameResolution.registryImport(key: key ?? "-", values: changes))
        check(String(data: file, encoding: .utf16)?.contains("[HKEY_CURRENT_USER\\Software\\Polygon Treehouse\\R\u{f6}ki]\n") == true,
              "regedit gets the name in UTF-16")
    }

    static let oldMode = "Screenmanager Is Fullscreen mode_h3981298716", newMode = "Screenmanager Fullscreen mode_h3630240806"
    static let newDefault = "Screenmanager Fullscreen mode Default_h401710285", native = "Screenmanager Resolution Use Native_h1405027254"
    static let width = "Screenmanager Resolution Width_h182942802", height = "Screenmanager Resolution Height_h2627697771"
    /// The MacBook with a TV beside it, in points and pixels, as `screenSizes` gives them.
    static let displays = [macBook, Size(width: 3024, height: 1964), tv, Size(width: 3840, height: 2160)]

    static func plan(_ values: [String: UInt32], _ version: Int? = 5, _ known: GameResolution.ScreenKnown? = nil, size: Size = macBook,
                     modeStays: Bool = false) -> (changes: [String: UInt32], next: GameResolution.ScreenKnown?, was: String?) {
        GameResolution.unityPlan(values, version: version, size: size, screens: displays, known: known, modeStays: modeStays)
    }

    /// EARTHLOCK (Unity 5.6.6, 31.12.2026): the first start opened a window as large as the screen, title bar and all.
    static func unityFirstStart() {
        for name in [oldMode, newMode, newDefault, native, width, height] {
            check(GameResolution.unityName(GameResolution.unityBase(name)) == name, "Unity's own number behind \(name)")
        }
        let old = plan([:], 5)
        check(old.changes == [oldMode: 1, width: 1512, height: 982] && old.was == "first start", "Unity 5, nothing stored: full screen (\(old))")
        check(plan([:], 2017).changes == old.changes, "Unity 2017 has the old name still")
        let new = plan([:], 2018)
        check(new.changes == [newMode: 1, newDefault: 3, native: 1, width: 1512, height: 982], "Unity 2018: the full-screen window (\(new))")
        check(plan([:], 6000).changes == new.changes, "and Unity 6")
        check(old.next == nil && new.next == nil, "the first start's picture says nothing about a choice")
        check(plan(["unity.player_session_count_h922449978": 1], 5).changes == old.changes, "a key without a screen in it: a first start still")
        check(plan([width: 1024, height: 768], 5).changes == old.changes, "nor does a size alone tell the mode")
        check(plan([:], nil).changes.isEmpty, "a Unity that can't be told: nothing, the name could be the wrong one")
        check(plan([:], 5, modeStays: true).changes.isEmpty, "the player's own arguments set the screen, or it's a VR game: nothing")
        check(plan([:], 5, size: Size(width: 0, height: 0)).changes.isEmpty, "no screen size: nothing")

        for own in [["-screen-fullscreen", "0"], ["-novid", "-Screen-Width", "1280"], ["-popupwindow"], ["-window-mode", "exclusive"]] {
            check(MacUnityScreen.setsScreen(own), "\(own) sets the screen")
        }
        check(!MacUnityScreen.setsScreen(["-force-d3d11", "-screen-quality", "Fantastic"]) && !MacUnityScreen.setsScreen([]), "other arguments don't")
        let launcher = (try? String(contentsOfFile: "Sources/Nightforge/Launcher.swift", encoding: .utf8)) ?? ""
        check(launcher.components(separatedBy: "GameResolution.fit(game, profile: profile, arguments: recipe.arguments + splitArguments(options.extraArgs),").count == 3,
              "both starts, through Steam and direct, say which arguments the game gets")
    }

    /// The window EARTHLOCK kept from that start, and windows that are the player's.
    static func unityWindow() {
        let own = [oldMode: 0, width: 1512, height: 982] as [String: UInt32]
        let healed = plan(own)
        check(healed.changes == [oldMode: 1] && healed.next == .waiting && healed.was == "window", "a window as large as the screen: full screen (\(healed))")
        check(plan(own, size: tv).changes == [oldMode: 1, width: 1920, height: 1080], "on the TV at the TV's size")
        check(plan(own, nil).changes == [oldMode: 1], "whatever its Unity is: the name is there")
        check(plan([newMode: 3, native: 0, width: 3024, height: 1964], 2021).changes == [newMode: 1, native: 1, width: 1512, height: 982],
              "Unity 2021, kept in Retina mode's pixels: the full-screen window, 1 and not 0")
        check(plan(own, 5, .seen).changes.isEmpty && plan(own, 5, .seen).next == .seen, "after a picture in full screen the window is the player's")
        check(plan(own, modeStays: true).changes.isEmpty && plan(own, modeStays: true).next == nil, "or their arguments', or a VR game's")
        for known in [nil, .waiting, .seen] as [GameResolution.ScreenKnown?] {
            let small = plan([oldMode: 0, width: 1280, height: 720], 5, known)
            check(small.changes.isEmpty && small.next == known, "a window of another size stays (\(String(describing: known)): \(small))")
        }
        // Cat Quest (Unity 2022.2) as its first start on the TV left it on 1.1.2027: macOS took the menu bar and the title off the height.
        let short = plan([newMode: 3, newDefault: 3, native: 0, width: 1920, height: 1018], 2022, size: tv)
        check(short.changes == [newMode: 1, native: 1, height: 1080] && short.next == .waiting, "a window short of the screen by its title: full screen (\(short))")
        for (window, screen, fills) in [(Size(width: 1920, height: 1018), tv, true), (Size(width: 1512, height: 914), macBook, true),
                                        (Size(width: 3024, height: 1824), Size(width: 3024, height: 1964), true), (Size(width: 1512, height: 850), macBook, false),
                                        (Size(width: 1920, height: 1080), Size(width: 1920, height: 1200), false), (Size(width: 1900, height: 1018), tv, false),
                                        (Size(width: 1920, height: 1200), tv, false)] {
            check(GameResolution.fillsScreen(window, [screen]) == fills, "\(window) on \(screen): \(fills ? "fills it" : "a size of its own")")
        }
        // "Hold the door!" as it stands on 31.12.2026, and a Unity 6 game, which keeps the window's size beside the full screen's.
        check(plan([oldMode: 0, width: 1024, height: 768]).changes.isEmpty, "Unity's own first window, 1024×768, stays")
        let six: [String: UInt32] = [newMode: 3, native: 1, width: 1512, height: 982, GameResolution.unityName("Screenmanager Resolution Window Width"): 1512,
                                     GameResolution.unityName("Screenmanager Resolution Window Height"): 827]
        check(plan(six, 6000).changes.isEmpty, "Unity 6: the window's own size counts, 1512×827")

        let full = [newMode: 0, native: 1, width: 1512, height: 982] as [String: UInt32]
        check(plan(full, 2021).changes.isEmpty && plan(full, 2021).next == .waiting, "in full screen at the right size: only noted, exclusive stays exclusive")
        check(plan(full, 2021, .seen).next == .seen, "what was seen stays seen")
        check(plan(full, 2021, .waiting).changes == [newMode: 0], "no picture since: the mode again, user.reg may lag behind the session")
        check(plan(full, 2021, .seen, size: tv, modeStays: true).changes == [width: 1920, height: 1080], "a full screen's size is kept right in any case")
    }

    /// Every order of a few starts, for a build that opens in full screen, one that opens in a window and one that does so whatever is stored
    /// for its first start. What has to hold: without a wish of the player's full screen by the second start with a picture;
    /// a window the player picked is taken back once at most; one of another size never.
    static func unityCourses() {
        enum Step: CaseIterable { case plays, fails, failsInWindow, picksWindow, picksSmall, picksFull }
        enum Build: CaseIterable { case full, window, stubborn }
        struct World: Hashable {
            var registry: [String: UInt32] = [:]
            var known: GameResolution.ScreenKnown?
            var wish: Step?
            var pictures = 0, takenBack = 0
        }
        let screenWindow = [oldMode: 0, width: 1512, height: 982] as [String: UInt32]
        var wrong: [String] = [], starts = 0
        for build in Build.allCases {
            var walked: Set<World> = [], open: [(World, [String])] = [(World(), ["\(build)"])]
            while let (world, course) = open.popLast() {
                guard walked.insert(world).inserted, course.count < 8 else { continue }
                for step in Step.allCases {
                    // Left out: a game seen in full screen before fails and leaves a window. It passes for the player's, whose window has to stay.
                    if step == .failsInWindow, world.known == .seen { continue }
                    var next = world
                    starts += 1
                    let first = world.registry[oldMode] == nil
                    let plan = plan(next.registry, 5, next.known)
                    next.registry.merge(plan.changes) { _, new in new }
                    next.known = plan.next
                    if first, build == .stubborn || build == .window && next.registry[oldMode] == nil { next.registry = screenWindow }
                    let isFull = next.registry[oldMode] ?? 1 == 1, here = (course + ["\(step)"]).joined(separator: " → ")
                    switch world.wish {
                    case .picksWindow?, .picksSmall?:
                        if isFull, world.registry[oldMode] == 0 { next.takenBack += 1 }
                        if world.wish == .picksSmall ? isFull : next.takenBack > 1 { wrong.append("the player's window goes: \(here)") }
                    default:
                        if !isFull, world.pictures > 0 || build != .stubborn { wrong.append("a window nobody picked: \(here)") }
                    }
                    switch step {
                    case .fails: break
                    case .failsInWindow: if world.wish == nil { next.registry = screenWindow }
                    default:
                        if next.known == .waiting { next.known = .seen }
                        next.pictures = min(next.pictures + 1, 2)
                        if step == .picksWindow { next.registry = screenWindow }
                        if step == .picksSmall { next.registry = [oldMode: 0, width: 1280, height: 720] }
                        if step == .picksFull { next.registry = [oldMode: 1, width: 1512, height: 982] }
                        if step != .plays { next.wish = step == .picksFull ? nil : step }
                    }
                    open.append((next, course + ["\(step)"]))
                }
            }
        }
        check(starts > 100, "the courses were walked (\(starts) starts)")
        check(wrong.isEmpty, "\(wrong.count) courses of a Unity game's screen: \(wrong.prefix(3))")
    }

    static func unreal() {
        let ue5 = fixture("GameUserSettings-UE5.ini")
        guard let fitted = GameResolution.unrealFitted(ue5, size: tv) else {
            check(false, "a UE5 game in a full-screen window gets the TV's size")
            return
        }
        let before = ue5.components(separatedBy: "\r\n"), after = fitted.components(separatedBy: "\r\n")
        check(before.count == after.count, "same lines, Windows line ends kept (\(before.count) → \(after.count))")
        let changed = zip(before, after).filter { $0 != $1 }.map(\.1)
        check(changed == ["ResolutionSizeX=1920", "ResolutionSizeY=1080",
                          "LastUserConfirmedResolutionSizeX=1920", "LastUserConfirmedResolutionSizeY=1080"],
              "only the four resolution lines change (\(changed))")
        check(GameResolution.unrealFitted(fitted, size: tv) == nil, "fitted once, the next start changes nothing")
        check(GameResolution.unrealFitted(ue5, size: macBook) == nil, "already the MacBook's size on the MacBook")

        // A game's own settings class, in exclusive full screen, with DesiredScreenHeight on.
        let subclass = fixture("GameUserSettings-subclass.ini")
        if let fitted = GameResolution.unrealFitted(subclass, size: tv) {
            let lines = fitted.components(separatedBy: "\r\n")
            let voyage = lines.drop { $0 != "[/Script/Voyage.VoyageGameUserSettings]" }
            check(voyage.contains("ResolutionSizeX=1920") && voyage.contains("LastUserConfirmedResolutionSizeY=1080"),
                  "the game's own section gets the TV's size")
            check(voyage.contains("bUseDesiredScreenHeight=False") && !voyage.contains("bUseDesiredScreenHeight=True"),
                  "DesiredScreenHeight off, so the resolution counts")
            check(voyage.contains("DesiredScreenWidth=1280") && voyage.contains("PreferredFullscreenMode=1"), "the rest stays")
            check(lines.first == ";METADATA=(Diff=true, UseCommands=true)" && lines[1] == "[/Script/Engine.GameUserSettings]"
                  && lines[2] == "bUseDesiredScreenHeight=False", "the engine's section and the header stay")
            check(!fitted.contains("ResolutionSizeX=1512"), "no old size left")
        } else {
            check(false, "a game's own settings section gets the TV's size")
        }
        // ABZU (Epic, Unreal 4.8): its own class with "Fullscreen=ON" and DesiredScreenWidth/Height, no
        // FullscreenMode – its file from the game test of 3.11.2026, when it came up 1920×1200 on the MacBook.
        let abzu = fixture("GameUserSettings-abzu.ini")
        if let fitted = GameResolution.unrealFitted(abzu, size: macBook) {
            let lines = fitted.components(separatedBy: .newlines)
            // Its full screen at 1512×982 crashed before the first window, a window that size started
            // (live test, 3.11.2026 evening).
            check(lines.contains("Fullscreen=OFF") && lines.contains("DesiredScreenWidth=1512") && lines.contains("DesiredScreenHeight=982"),
                  "ABZU: a window at the screen's size, Nightforge's full screen does the rest")
            // Its pak's defaults, which the saved file leaves out, are 1920×1080 in exclusive full screen
            // (switched the Mac to 1920×1200 after the intro); Unreal's sizes at 1512×982 died at the
            // start (live tests 4.11.2026). Only the mode: a window without a frame over the screen.
            check(lines.contains("FullscreenMode=1") && lines.contains("LastConfirmedFullscreenMode=1") && !fitted.contains("ResolutionSize"),
                  "…and Unreal's mode a full-screen window, its sizes unwritten")
            check(lines.contains("PreferredFullscreenMode=0") && lines.contains("bUseDesktopResolutionForFullscreen=False")
                  && lines.contains("Shadows=HIGH") && lines.contains("sg.ShadowQuality=3")
                  && !fitted.contains("DesiredScreenWidth=1280") && !fitted.contains("Fullscreen=ON"), "the rest stays, the old size goes")
            check(fitted.utf8.filter { $0 == 13 }.count == fitted.utf8.filter { $0 == 10 }.count
                  && fitted.utf8.filter { $0 == 10 }.count == abzu.utf8.filter { $0 == 10 }.count + 2,
                  "CRLF kept, Unreal's two mode keys added")
            check(GameResolution.unrealFitted(fitted, size: macBook) == nil, "fitted once, the next start changes nothing")
            if let tvFitted = GameResolution.unrealFitted(fitted, size: tv, screens: [tv, macBook]) {
                check(tvFitted.contains("DesiredScreenWidth=\(tv.width)") && tvFitted.contains("Fullscreen=OFF")
                      && tvFitted.contains("FullscreenMode=1") && !tvFitted.contains("=1512"),
                      "the window written for the MacBook grows to the TV")
            } else {
                check(false, "the window written for the MacBook grows to the TV")
            }
        } else {
            check(false, "ABZU's older settings get a window at the MacBook's size")
        }
        // What 65e2983 left behind: full screen at the screen's size, the desktop's resolution.
        let crashed = abzu.replacingOccurrences(of: "DesiredScreenWidth=1280", with: "DesiredScreenWidth=1512")
            .replacingOccurrences(of: "DesiredScreenHeight=720", with: "DesiredScreenHeight=982")
            .replacingOccurrences(of: "bUseDesktopResolutionForFullscreen=False", with: "bUseDesktopResolutionForFullscreen=True")
        check(GameResolution.unrealFitted(crashed, size: macBook)?.contains("Fullscreen=OFF") == true,
              "a file already at the screen's size in full screen becomes a window")
        check(GameResolution.olderFitted(["Fullscreen": "True", "DesiredScreenWidth": "1512", "DesiredScreenHeight": "982",
                                          "FullscreenMode": "1", "LastConfirmedFullscreenMode": "1"],
                                         size: macBook) == ["Fullscreen": "False"], "True becomes False, the game's own word")
        check(GameResolution.unrealFitted(abzu.replacingOccurrences(of: "VSync=ON", with: "VSync=ON\r\nFullscreenMode=0"), size: macBook)?
                .contains("FullscreenMode=1") == true, "ABZU's kind with FullscreenMode 0 gets the full-screen window too, not the exclusive mode")
        check(GameResolution.olderFitted(["Fullscreen": "Borderless", "DesiredScreenWidth": "1280", "DesiredScreenHeight": "720"], size: macBook) == nil,
              "a word it doesn't know: left alone")
        let windowed = abzu.replacingOccurrences(of: "Fullscreen=ON", with: "Fullscreen=OFF")
        check(GameResolution.unrealFitted(windowed, size: macBook, screens: [macBook]) == nil
              && GameResolution.unrealFitted(windowed, size: tv, screens: [tv, macBook]) == nil,
              "a window the player chose (1280×720) stays as it is")
        check(GameResolution.unrealFitted("[/Script/Game.Settings]\nFullscreen=ON\nShadows=HIGH\n", size: tv) == nil,
              "the older kind without a stored size: nothing invented")
        check(GameResolution.unrealFitted(fixture("GameUserSettings-windowed.ini"), size: tv) == nil, "a windowed Unreal game stays a window")
        check(GameResolution.unrealFitted("[/Script/Engine.GameUserSettings]\nbUseVSync=False\n", size: tv) == nil,
              "no FullscreenMode yet (before the game's first start): nothing to go by")
        check(GameResolution.unrealFitted("[/Script/Engine.GameUserSettings]\nFullscreenMode=1\n", size: tv) == nil,
              "nothing invented: no resolution stored, none written")
    }

    /// A profile's own format (`GameProfile.resolution`): Mafia II's videoconfig.cfg and an .ini.
    static func ownFormat() {
        typealias Saved = GameProfile.SavedResolution
        let mafia = Saved(root: "WinAppDataLocal", path: "2K Games/Mafia II/Saves/videoconfig.cfg",
                          fields: .init(width: 2, height: 3, fullscreen: 4))

        // The live test on 1.11.: full screen at the MacBook's size, now on the 1080p TV alone.
        check(GameResolution.savedFitted(fixture("videoconfig-macbook.cfg"), mafia, size: tv) == "0 0 1920 1080 1 0 0 1",
              "Mafia II full screen at 1512×982 on the TV: 1920×1080, the other values kept")
        check(GameResolution.savedFitted(fixture("videoconfig-macbook.cfg"), mafia, size: macBook) == nil,
              "on the MacBook its own size stays")
        check(GameResolution.savedFitted(fixture("videoconfig-window.cfg"), mafia, size: tv) == nil,
              "in a window: left as the player chose")
        check(GameResolution.savedFitted(fixture("videoconfig-720p.cfg"), mafia, size: tv) == "0 0 1920 1080 1 0 0 1\r\n",
              "full screen at 1280×720, which the TV has: the TV's too – Wine gives a mode back when the game loses the front")
        // The monitor test on 1.11.: the TV's size left in the file, the game in a corner of the 2560×1440 monitor.
        check(GameResolution.savedFitted("0 0 1920 1080 1 0 0 1", mafia, size: Size(width: 2560, height: 1440)) == "0 0 2560 1440 1 0 0 1",
              "Mafia II after the TV, on a 2560×1440 monitor: the monitor's size")
        check(GameResolution.savedFitted("0 0 3024 1964 1 0 0 1\r\n", mafia, size: tv) == "0 0 1920 1080 1 0 0 1\r\n",
              "the Retina size from a stale session: fitted, the Windows line end kept")
        check(GameResolution.savedFitted("0 0 1512", mafia, size: tv) == nil, "too few values: nothing touched")
        check(GameResolution.savedFitted("", mafia, size: tv) == nil, "an empty file: nothing")
        check(GameResolution.savedFitted("0 0 wide 982 1 0 0 1", mafia, size: tv) == nil, "not a number: nothing")
        let alwaysFull = Saved(path: "res.txt", fields: .init(width: 0, height: 1))
        check(GameResolution.savedFitted("1512 982", alwaysFull, size: tv) == "1920 1080",
              "no full-screen value: a full-screen game")

        // An .ini file, with true/false.
        let ini = Saved(path: "settings.ini", section: "Video", keys: .init(width: "ResX", height: "ResY", fullscreen: "Fullscreen"),
                        fullscreenOn: ["true"])
        let text = fixture("settings-ini.ini")
        if let fitted = GameResolution.savedFitted(text, ini, size: tv) {
            let lines = fitted.components(separatedBy: "\r\n")
            check(lines.contains("ResX=1920") && lines.contains("ResY=1080"), "the .ini's width and height")
            check(lines.contains("Fullscreen=true") && lines.contains("VSync=1") && lines.contains("Volume=80"), "everything else stays")
            check(!fitted.contains("1512"), "no old size left")
        } else {
            check(false, "an .ini set to full screen at a size the TV lacks gets the TV's")
        }
        check(GameResolution.savedFitted(text.replacingOccurrences(of: "Fullscreen=true", with: "Fullscreen=false"), ini, size: tv) == nil,
              "an .ini set to a window stays")
    }

    /// Where the settings are found: app.info next to a Unity program, GameUserSettings.ini in the prefix.
    static func folders() {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("game-resolution-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func write(_ path: String, _ text: String = "") {
            let file = root.appendingPathComponent(path)
            try? fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? text.write(to: file, atomically: true, encoding: .utf8)
        }

        write("Overcooked2/Overcooked2.exe")
        write("Overcooked2/Overcooked2_Data/app.info", "Team17\nOvercooked2")
        write("Overcooked2/Overcooked2_Data/Managed/Assembly-CSharp.dll")
        check(GameResolution.unityKeys(installDir: root.appendingPathComponent("Overcooked2")) == [#"Software\Team17\Overcooked2"#],
              "Overcooked 2's key from its app.info")
        write("Nested/Game/Nested_Data/app.info", "Studio\nNested")
        check(GameResolution.unityKeys(installDir: root.appendingPathComponent("Nested")) == [#"Software\Studio\Nested"#],
              "a Unity program one folder down")
        check(GameResolution.unityKeys(installDir: root.appendingPathComponent("Missing")).isEmpty, "no Unity, no key")
        write("Overcooked2/Overcooked2_Data/globalgamemanagers", "\0\0\0\u{11}\0\0\05.6.6f2\0\0")
        let programs = GameResolution.unityPrograms(installDir: root.appendingPathComponent("Overcooked2"))
        check(programs.count == 1 && programs.first?.version == 5, "with the Unity that built it (\(programs))")
        check(GameResolution.unityPrograms(installDir: root.appendingPathComponent("Nested")).first.map { $0.version == nil } == true, "unknown without its data")

        let prefix = root.appendingPathComponent("Prefix")
        let places = SaveTransfer.Places(prefix: prefix, windowsUser: "tester")
        let local = "Prefix/drive_c/users/tester/AppData/Local"
        write("Palworld/Pal/Binaries/Win64/Palworld-Win64-Shipping.exe")
        write("Palworld/Engine/Binaries/Win64/CrashReportClient.exe")
        write("\(local)/Pal/Saved/Config/Windows/GameUserSettings.ini", "[/Script/Engine.GameUserSettings]")
        write("\(local)/Pal/Saved/Config/CrashReportClient/UECC-Windows-1/GameUserSettings.ini")
        write("\(local)/Engine/Saved/Config/Windows/GameUserSettings.ini")
        let pal = GameResolution.unrealSettings(installDir: root.appendingPathComponent("Palworld"), places: places)
        check(pal.map(\.path) == [prefix.appendingPathComponent("drive_c/users/tester/AppData/Local/Pal/Saved/Config/Windows/GameUserSettings.ini").path],
              "UE5: the project folder's settings, not the engine's or the crash reporter's (\(pal.map(\.lastPathComponent)))")

        write("Old Game/OldGame/Binaries/Win64/OldGame-Win64-Shipping.exe")
        write("Prefix/drive_c/users/tester/Documents/My Games/OldGame/Saved/Config/WindowsNoEditor/GameUserSettings.ini")
        check(GameResolution.unrealSettings(installDir: root.appendingPathComponent("Old Game"), places: places).count == 1,
              "UE4 in Documents\\My Games, WindowsNoEditor")
        write("Flat/Flat-Win64-Shipping.exe")
        write("\(local)/Flat/Saved/Config/Windows/GameUserSettings.ini")
        check(GameResolution.unrealSettings(installDir: root.appendingPathComponent("Flat"), places: places).count == 1,
              "the project named after its program")
        check(GameResolution.unrealSettings(installDir: root.appendingPathComponent("Overcooked2"), places: places).isEmpty,
              "a Unity game has no GameUserSettings.ini")
        // Hogwarts Legacy (24.12.2026): no -Shipping in its program's name, its project is Phoenix, its files are under the program's.
        write("Hogwarts/HogwartsLegacy.exe")
        write("Hogwarts/Phoenix/Binaries/Win64/HogwartsLegacy.exe")
        write("Hogwarts/Engine/Binaries/Win64/CrashReportClient.exe")
        write("\(local)/HogwartsLegacy/Saved/Config/WindowsNoEditor/GameUserSettings.ini")
        write("\(local)/HogwartsLegacy/Saved/Config/CrashReportClient/UE4CC-Windows-1/GameUserSettings.ini")
        write("\(local)/CrashReportClient/Saved/Config/WindowsNoEditor/GameUserSettings.ini")
        let hogwarts = GameResolution.unrealSettings(installDir: root.appendingPathComponent("Hogwarts"), places: places)
        check(hogwarts.map(\.path) == [prefix.appendingPathComponent("drive_c/users/tester/AppData/Local/HogwartsLegacy/Saved/Config/WindowsNoEditor/GameUserSettings.ini").path],
              "Hogwarts Legacy: its program's folder, not the crash reporter's (\(hogwarts.map(\.path)))")
        // A prefix begun with winecx has "crossover" alone: Hogwarts kept 1512×982 on the TV, its file was looked for under the player's name.
        write("Fresh/drive_c/users/crossover/AppData/Local/HogwartsLegacy/Saved/Config/WindowsNoEditor/GameUserSettings.ini")
        let fresh = SaveTransfer.Places.ofGames(prefix: root.appendingPathComponent("Fresh"), userName: "tester")
        check(fresh.windowsUser == "crossover" && GameResolution.unrealSettings(installDir: root.appendingPathComponent("Hogwarts"), places: fresh).count == 1,
              "the engine's own user folder is found")
        check(SaveTransfer.Places.ofGames(prefix: prefix, userName: "tester").windowsUser == "tester", "an older prefix keeps the player's folder")
        check(SaveTransfer.Places.ofGames(prefix: root.appendingPathComponent("None"), userName: "tester").windowsUser == "crossover", "no prefix yet: the name winecx will give")
        let fitSource = (try? String(contentsOfFile: "Sources/Nightforge/GameResolution.swift", encoding: .utf8)) ?? ""
        check(fitSource.contains("places: SaveTransfer.Places = SaveTransfer.Places.ofGames()"), "the fit before a start looks there")
        write("NoEngine/Tool/Binaries/Win64/Tool.exe")
        write("\(local)/Tool/Saved/Config/Windows/GameUserSettings.ini")
        check(GameResolution.unrealSettings(installDir: root.appendingPathComponent("NoEngine"), places: places).isEmpty,
              "without Unreal's engine beside it only a -Shipping program counts")
        let tv = GameResolution.unrealFitted("""
            [/Script/Phoenix.PhoenixGameSettings]
            MonitorIdx=0
            ResolutionSizeX=1512
            ResolutionSizeY=982
            LastUserConfirmedResolutionSizeX=1512
            LastUserConfirmedResolutionSizeY=982
            WindowPosX=-1
            FullscreenMode=1
            DesiredScreenWidth=1512
            [/Script/Engine.GameUserSettings]
            bUseDesiredScreenHeight=False
            """, size: .init(width: 1920, height: 1080)) ?? ""
        check(tv.contains("\nResolutionSizeX=1920\n") && tv.contains("\nResolutionSizeY=1080\n") && tv.contains("LastUserConfirmedResolutionSizeX=1920")
              && tv.contains("MonitorIdx=0") && tv.contains("WindowPosX=-1") && tv.contains("\nDesiredScreenWidth=1512\n"),
              "its section follows the screen, the rest stays: \(tv)")

        // A folder the game links elsewhere isn't written through: the atomic write would land at its end.
        write("Outside/Saved/Config/Windows/GameUserSettings.ini", "[/Script/Engine.GameUserSettings]")
        write("Linked/Linked/Binaries/Win64/Linked-Win64-Shipping.exe")
        try? fm.createSymbolicLink(at: prefix.appendingPathComponent("drive_c/users/tester/AppData/Local/Linked"),
                                   withDestinationURL: root.appendingPathComponent("Outside"))
        check(GameResolution.unrealSettings(installDir: root.appendingPathComponent("Linked"), places: places).isEmpty,
              "Unreal's settings behind a project folder linked out of the prefix: left alone")
        typealias Saved = GameProfile.SavedResolution
        let mafia = Saved(root: "WinAppDataLocal", path: "2K Games/Mafia II/Saves/videoconfig.cfg", fields: .init(width: 2, height: 3))
        check(GameResolution.savedFile(mafia, installDir: root, places: places)?.path
              == prefix.appendingPathComponent("drive_c/users/tester/AppData/Local/2K Games/Mafia II/Saves/videoconfig.cfg").path,
              "a profile's file in its root")
        let linked = Saved(root: "WinAppDataLocal", path: "Linked/Saved/Config/Windows/GameUserSettings.ini", section: "S",
                           keys: .init(width: "W", height: "H"))
        check(GameResolution.savedFile(linked, installDir: root, places: places) == nil, "and none behind a link out of it")
        write("Game/settings.ini")
        try? fm.createSymbolicLink(at: root.appendingPathComponent("Game/Config"), withDestinationURL: root.appendingPathComponent("Outside"))
        let inGame = Saved(path: "settings.ini", section: "Video", keys: .init(width: "W", height: "H"))
        let throughLink = Saved(path: "Config/Saved/Config/Windows/GameUserSettings.ini", section: "Video", keys: .init(width: "W", height: "H"))
        check(GameResolution.savedFile(inGame, installDir: root.appendingPathComponent("Game"), places: places) != nil
              && GameResolution.savedFile(throughLink, installDir: root.appendingPathComponent("Game"), places: places) == nil,
              "in the game folder the same: its own file yes, one behind a link out no")
    }
}

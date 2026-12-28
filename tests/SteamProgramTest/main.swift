// Checks which program starts a Steam game (SteamProgram), with Steam's files made up in a
// temporary folder – never the localconfig.vdf of a real Steam:
// - appinfo's launch options: Rocket League's without anti-cheat starts another program
//   (RocketLeague.exe, type option1) and goes by steam://launch; 7 Days to Die's keeps its program
//   and only adds arguments (antiCheatOffArguments, as before).
// - The program choice of the options, a profile's and D3DMetal's DirectX 12 program (GameProgram)
//   reach Steam as LaunchOptions "\"…\" %command%" – or as Steam's own launch option when it has one.
// - localconfig.vdf: the LaunchOptions line comes and goes, the rest stays as Steam wrote it, and
//   the player's own LaunchOptions are never touched.
// tests/SteamProgramTest/run.sh
import Foundation

@main
struct SteamProgramTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let fm = FileManager.default
    static let temp = fm.temporaryDirectory.appendingPathComponent("SteamProgramTest-\(UUID().uuidString)", isDirectory: true)
    static let steam = temp.appendingPathComponent("Steam", isDirectory: true)
    static let common = steam.appendingPathComponent("steamapps/common", isDirectory: true)

    static func main() {
        try? fm.createDirectory(at: steam.appendingPathComponent("appcache"), withIntermediateDirectories: true)
        try? appinfo(apps).write(to: steam.appendingPathComponent("appcache/appinfo.vdf"))
        launchEntries()
        deepFiles()
        routes()
        launchOptionsValue()
        editing()
        accounts()
        steamCommands()
        licences()
        launchChoices()
        try? fm.removeItem(at: temp)
        print(failures == 0 ? "✓ SteamProgram" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// Steam's licences from its real files, read only: appinfo's list, the signed-in account's answers.
    static func licences() {
        let root = temp.appendingPathComponent("SteamLicences", isDirectory: true)
        func file(_ path: String, _ text: String) {
            let url = root.appendingPathComponent(path)
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data(text.utf8).write(to: url)
        }
        func eulas(_ entries: [(String, KV)]) -> [(String, KV)] { [("common", .object([("eulas", .object(entries))]))] }
        func eula(_ id: String, version: Int? = nil, countries: String? = nil) -> KV {
            var pairs: [(String, KV)] = [("id", .string(id)), ("name", .string("EULA")), ("url", .string("https://example.com/\(id)"))]
            if let version { pairs.append(("version", .int(Int32(version)))) }
            if let countries { pairs.append(("countries", .string(countries))) }
            return .object(pairs)
        }
        try? fm.createDirectory(at: root.appendingPathComponent("appcache"), withIntermediateDirectories: true)
        try? appinfo([
            (1_426_210, eulas([("0", eula("1426210_eula_1"))])),
            (108_600, eulas([("0", eula("108600_eula_1", version: 11))])),
            (480, eulas([("0", eula("480_eula_0")), ("1", eula("480_eula_1", countries: "US"))])),
            (550, []),
        ]).write(to: root.appendingPathComponent("appcache/appinfo.vdf"))
        check(SteamCatalog.licences(appID: 1_426_210, steamRoot: root) == [SteamLicence.Entry(id: "1426210_eula_1", version: 0)],
              "the id, not the entry's number, and no version is 0")
        check(SteamCatalog.licences(appID: 108_600, steamRoot: root) == [SteamLicence.Entry(id: "108600_eula_1", version: 11)], "with its version")
        check(SteamCatalog.licences(appID: 480, steamRoot: root).contains(SteamLicence.Entry(id: "480_eula_1", version: 0, countries: "US")), "with its countries")
        check(SteamCatalog.licences(appID: 550, steamRoot: root).isEmpty && SteamCatalog.licences(appID: 7, steamRoot: root).isEmpty, "none, or a game Steam doesn't know")

        func open(_ appID: Int) -> Bool {
            SteamLicenceFiles.stillOpen(entries: SteamCatalog.licences(appID: appID, steamRoot: root), steamRoot: root)
        }
        check(!open(1_426_210), "no signed-in account to look at: nothing is said")
        file("config/loginusers.vdf", "\"users\"\n{\n\t\"76561197972611406\"\n\t{\n\t\t\"AccountName\"\t\"test\"\n\t\t\"MostRecent\"\t\"1\"\n\t}\n}\n")
        file("userdata/0/config/localconfig.vdf", "\t\"1426210_eula_1\"\t\t\"0\"\n")
        file("userdata/12345678/config/localconfig.vdf", "\t\"108600_eula_1\"\t\t\"11\"\r\n\t\"480_eula_0\"\t\t\"0\"\r\n")
        check(open(1_426_210), "another folder's answer isn't this account's")
        check(!open(108_600), "answered")
        check(!open(480), "answered, and the US-only one doesn't count")
        check(!open(550), "a game without a licence")

        func record(_ appID: Int, in folder: URL? = nil) -> Bool? {
            SteamLicenceFiles.openInConfig(entries: SteamCatalog.licences(appID: appID, steamRoot: root), steamRoot: folder ?? root)
        }
        check(record(1_426_210) == true, "open in Steam's record")
        check(record(108_600) == false, "answered there")
        check(record(550) == nil, "a game without a licence: nothing to look for")
        check(record(1_426_210, in: root.appendingPathComponent("nowhere")) == nil, "no account to look at: it can't be told")
        let before = (try? Data(contentsOf: root.appendingPathComponent("userdata/12345678/config/localconfig.vdf")))
        file("logs/webhelper_js.txt", "[2026] SteamUI: INFO: accepted eula 1426210_eula_1\r\n")
        check(!open(1_426_210), "answered a moment ago: localconfig has it only later")
        check(record(1_426_210) == true, "the log's word isn't the record's")
        check((try? Data(contentsOf: root.appendingPathComponent("userdata/12345678/config/localconfig.vdf"))) == before, "Steam's file as it was")
    }

    // MARK: Binary KeyValues as Steam writes them (as in StoreFactsTest)

    indirect enum KV {
        case object([(String, KV)])
        case string(String)
        case int(Int32)
    }

    static func le32(_ value: UInt32) -> [UInt8] { (0..<4).map { UInt8(value >> (8 * $0) & 0xFF) } }
    static func le64(_ value: UInt64) -> [UInt8] { (0..<8).map { UInt8(value >> (8 * UInt64($0)) & 0xFF) } }

    static func encode(_ pairs: [(String, KV)], table: inout [String]) -> [UInt8] {
        var out: [UInt8] = []
        for (key, value) in pairs {
            switch value {
            case .object: out.append(0)
            case .string: out.append(1)
            case .int: out.append(2)
            }
            if let index = table.firstIndex(of: key) {
                out += le32(UInt32(index))
            } else {
                table.append(key)
                out += le32(UInt32(table.count - 1))
            }
            switch value {
            case .object(let children): out += encode(children, table: &table)
            case .string(let text): out += Array(text.utf8) + [0]
            case .int(let number): out += le32(UInt32(bitPattern: number))
            }
        }
        return out + [8]
    }

    static func appinfo(_ apps: [(Int, [(String, KV)])]) -> Data {
        var table: [String] = []
        var body: [UInt8] = []
        for (appID, info) in apps {
            let kv = encode([("appinfo", .object(info))], table: &table)
            let header = [UInt8](repeating: 0, count: 60)
            body += le32(UInt32(appID)) + le32(UInt32(header.count + kv.count)) + header + kv
        }
        body += le32(0)
        let tableOffset = 16 + body.count
        var strings = le32(UInt32(table.count))
        for key in table { strings += Array(key.utf8) + [0] }
        return Data(le32(0x0756_4429) + le32(1) + le64(UInt64(tableOffset)) + body + strings)
    }

    /// One launch option of config/launch.
    static func option(_ executable: String, type: String = "default", os: String = "windows", arguments: String = "",
                       description: String = "", betaKey: String = "", german: String = "", condition: (String, String)? = nil,
                       workingDir: String = "") -> KV {
        var config: [(String, KV)] = os.isEmpty ? [] : [("oslist", .string(os))]
        // Steam writes "BetaKey" too (Overwatch): keys are read without case.
        if !betaKey.isEmpty { config.append(("BetaKey", .string(betaKey))) }
        if let condition { config.append((condition.0, .string(condition.1))) }
        var pairs: [(String, KV)] = [("executable", .string(executable)), ("type", .string(type))]
        if !arguments.isEmpty { pairs.append(("arguments", .string(arguments))) }
        if !description.isEmpty { pairs.append(("description", .string(description))) }
        if !german.isEmpty { pairs.append(("description_loc", .object([("english", .string(description)), ("german", .string(german))]))) }
        if !workingDir.isEmpty { pairs.append(("workingdir", .string(workingDir))) }
        pairs.append(("config", .object(config)))
        return .object(pairs)
    }

    static func game(_ name: String, _ installdir: String, _ launch: [(String, KV)]) -> [(String, KV)] {
        [("common", .object([("name", .string(name)), ("type", .string("Game"))])),
         ("config", .object([("installdir", .string(installdir)), ("launch", .object(launch))]))]
    }

    static let rocketLeague = 252950, sevenDays = 251570, control = 870780, cyberpunk = 1091500, twin = 9001
    static let benchmark = 3_132_990, oxyRail = 3_907_790, drawful = 442_070, overwatch = 2_357_570, zomboid = 108_600
    static let withDLC = 9002, otherFolder = 9003

    /// Launch options as Steam's catalog has them (api.steamcmd.net, 3.11.2026) – Twin is made up:
    /// two options of the same type.
    static let apps: [(Int, [(String, KV)])] = [
        (rocketLeague, game("Rocket League", "rocketleague", [
            ("0", option("Binaries/Win64/RocketLeague_EAC.exe")),
            ("1", option("RocketLeague.app/Contents/MacOS/TAGame", os: "macos")),
            ("2", option("Binaries/Linux/RocketLeague", os: "linux")),
            ("4", option("Binaries/Win64/RocketLeague.exe", type: "option1",
                         description: "Rocket League with Anti-Cheat Disabled (Mods and Limited Online Play)")),
        ])),
        (sevenDays, game("7 Days to Die", "7 Days To Die", [
            ("0", option("7dLauncher.exe", type: "none", arguments: "-from-steam", description: "Launch game")),
            ("2", option("7dLauncher.app", type: "none", os: "macos", arguments: "-from-steam")),
            ("6", option("7dLauncher.exe", type: "none", arguments: "-show-launcher -from-steam", description: "Show game launcher")),
            ("9", option("7dLauncher.exe", type: "", arguments: "-from-steam -forceeac off", description: "Launch game without EAC")),
        ])),
        (control, game("Control", "Control", [
            ("0", option("Control.exe", type: "none")),
            ("1", option("Game.app", os: "macos")),
        ])),
        (cyberpunk, game("Cyberpunk 2077", "Cyberpunk 2077", [
            ("1", option("redprelauncher.exe")),
            ("2", option("bin\\x64\\Cyberpunk2077.exe", os: "", description: "Cyberpunk2077 early access", betaKey: "pc_preview_a")),
            ("3", option("Cyberpunk2077.app", os: "macos")),
        ])),
        (twin, game("Twin", "Twin", [
            ("0", option("Game.exe")),
            ("1", option("Game_DX12.exe", type: "option1", description: "DirectX 12")),
            ("2", option("Game_Vulkan.exe", type: "option1", description: "Vulkan")),
        ])),
        // As this Mac's two Steams have them in appinfo.vdf (23.11.2026); the German name of the benchmark's is made up.
        (benchmark, game("Black Myth: Wukong Benchmark Tool", "BlackMythWukongBenchmarkTool", [
            ("0", option("b1_benchmark.exe", description: "Run Benchmark Tool", german: "Benchmark starten")),
            ("1", option("b1_benchmark.exe", type: "", arguments: "-saferender", description: "Run Benchmark Tool (Compatibility Mode)")),
        ])),
        (oxyRail, game("OxyRail", "OxyRail", [
            ("1", option("Oxygen Train.exe", type: "option1", description: "Normal Launch (Recommended)")),
            ("2", option("OxygenTrainLauncher.exe", type: "option2", description: "Repair Launch (Select if the game won't start)")),
        ])),
        (drawful, game("Drawful 2", "Drawful 2", [
            ("0", option("Drawful 2.exe", type: "option2", description: "Standalone")),
            ("1", option("Drawful 2.app", type: "option2", os: "macos", description: "Standalone")),
            ("2", option("Launcher.sh", type: "none", os: "linux", description: "Launch")),
            ("3", option("mpLauncher.sh", type: "option1", os: "macos", description: "in the Jackbox Games Megapicker")),
            ("4", option("launch_mp.bat", type: "option1", arguments: "game/drawful-2", description: "in The Jackbox Games Megapicker")),
            ("5", option("launch_megapicker.exe", type: "option1", arguments: "product/drawful-2", description: "via The Jackbox Games Megapicker")),
            ("6", option("launch_megapicker", type: "option1", os: "macos", arguments: "product/drawful-2", description: "via The Jackbox Games Megapicker")),
        ])),
        (overwatch, game("Overwatch", "Overwatch", [
            ("0", option("Overwatch.exe", type: "", os: "")),
            ("1", option("Overwatch.exe", type: "", os: "", arguments: "--BNetEnabled --cluster proac", description: "Review Branch Args", betaKey: "review")),
            ("2", option("Overwatch.exe", type: "", os: "", arguments: "--BNetServer test --BnetEnabled", description: "steam1 branch args", betaKey: "steam1")),
        ])),
        (zomboid, game("Project Zomboid", "ProjectZomboid", [
            ("1", option("Project Zomboid.app", type: "", os: "macos")),
            ("5", option("Project Zomboid.app", type: "", os: "macos", arguments: "-safemode", description: "Compatibility Mode")),
            ("8", option("ProjectZomboid64.exe", description: "64 Bit")),
            ("9", option("ProjectZomboid64.bat", type: "", description: "Alternate Launch (May work when default fails)")),
            ("10", option("ProjectZomboid64.exe", type: "", arguments: "-safemode", description: "Compatibility Mode")),
        ])),
        // Made up: an option Steam offers only with a DLC, and one that starts in another folder.
        (withDLC, game("With DLC", "WithDLC", [
            ("0", option("Game.exe")),
            ("1", option("Game.exe", type: "", arguments: "-dlc", description: "Expansion", condition: ("ownsdlc", "9100"))),
        ])),
        (otherFolder, game("Other Folder", "OtherFolder", [
            ("0", option("Game.exe")),
            ("1", option("Game.exe", type: "", arguments: "-tools", description: "Tools", workingDir: "tools")),
        ])),
    ]

    /// An appinfo.vdf whose objects nest without end (a Windows program can write the file): no crash, no entries
    /// – the recursion stops at a fixed depth. 200,000 levels overflowed the stack before.
    static func deepFiles() {
        let root = temp.appendingPathComponent("deep-steam", isDirectory: true)
        try? fm.createDirectory(at: root.appendingPathComponent("appcache"), withIntermediateDirectories: true)
        let levels = 200_000
        let table = ["appinfo", "a"]
        var kv: [UInt8] = [0] + le32(0)                                  // "appinfo": {
        for _ in 0..<levels { kv += [0] + le32(1) }                      // "a": { … the same again
        kv += [UInt8](repeating: 8, count: levels + 2)                   // … and all closed
        let header = [UInt8](repeating: 0, count: 60)
        var body = le32(UInt32(control)) + le32(UInt32(header.count + kv.count)) + header + kv
        body += le32(0)
        var strings = le32(UInt32(table.count))
        for key in table { strings += Array(key.utf8) + [0] }
        let file = Data(le32(0x0756_4429) + le32(1) + le64(UInt64(16 + body.count)) + body + strings)
        try? file.write(to: root.appendingPathComponent("appcache/appinfo.vdf"))
        check(SteamCatalog.launchEntries(appID: control, steamRoot: root).isEmpty, "a file with objects nested 200,000 deep: no entries, and still here")
        // The same game with a normal file is read as ever.
        check(!entries(control).isEmpty, "…and a normal file still gives its entries")
    }

    /// A game folder with empty programs.
    static func folder(_ name: String, _ programs: [String]) -> URL {
        let dir = common.appendingPathComponent(name, isDirectory: true)
        for program in programs {
            let file = dir.appendingPathComponent(program)
            try? fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            fm.createFile(atPath: file.path, contents: Data())
        }
        return dir
    }

    static func entries(_ appID: Int) -> [SteamCatalog.LaunchEntry] { SteamCatalog.launchEntries(appID: appID, steamRoot: steam) }

    static func launchEntries() {
        let rl = entries(rocketLeague)
        check(rl.map(\.executable) == ["Binaries/Win64/RocketLeague_EAC.exe", "Binaries/Win64/RocketLeague.exe"],
              "Rocket League: its two Windows options, default first: \(rl.map(\.executable))")
        check(rl.map(\.type) == ["default", "option1"], "with their types")
        check(SteamCatalog.antiCheatOff(rl)?.executable == "Binaries/Win64/RocketLeague.exe", "its option without anti-cheat")
        check(SteamCatalog.antiCheatOffArguments(rl).isEmpty, "another program: no arguments added to the default option")
        check(SteamProgram.storeProgram(rl) == "Binaries/Win64/RocketLeague.exe", "counted as the store's program")
        check(SteamCatalog.antiCheatOffArguments(appID: sevenDays, steamRoot: steam) == ["-forceeac", "off"],
              "7 Days to Die: the same program, its option's arguments as before")
        check(SteamProgram.storeProgram(entries(sevenDays)) == "7dLauncher.exe", "7 Days to Die keeps its program")
        check(SteamProgram.storeProgram(entries(control)) == "Control.exe" && SteamCatalog.antiCheatOff(entries(control)) == nil,
              "Control: Steam's one Windows program")
        check(entries(cyberpunk).last?.betaKey == "pc_preview_a", "an option for a beta branch says so")
        check(entries(424242).isEmpty && SteamProgram.storeProgram([]) == nil, "a game Steam doesn't know: nothing")

        // Steam for Mac asks which option when there are several (Drawful 2, 8.11.): Steam's first, by its type.
        typealias Entry = SteamCatalog.LaunchEntry
        let drawful = [Entry(executable: "Drawful 2.app", type: "option2", description: "Standalone"),
                       Entry(executable: "mpLauncher.sh", type: "option1", description: "in the Jackbox Games Megapicker"),
                       Entry(executable: "launch_megapicker", arguments: "product/drawful-2", type: "option1", betaKey: "latest")]
        check(SteamProgram.macLaunchType(drawful) == "Option2", "Drawful 2 on the Mac: its standalone option, by type")
        let untyped = [Entry(executable: "Game.app", type: "none"), Entry(executable: "Editor.app", type: "none")]
        check(SteamProgram.macNeedsApplaunch(untyped, hasArguments: false), "several options of type none: -applaunch, steam://launch has no name for them")
        check(SteamProgram.macNeedsApplaunch([Entry(executable: "Game.app"), Entry(executable: "Server.app")], hasArguments: false), "no type at all: the same")
        check(!SteamProgram.macNeedsApplaunch(drawful, hasArguments: false), "Drawful 2 has a name: steam://launch stays")
        check(SteamProgram.macNeedsApplaunch(drawful, hasArguments: true), "with the player's arguments, which steam://launch doesn't carry: -applaunch")

        // Which way a Steam for Mac start goes (macHandOver): arguments never by steam://run//…, where Steam asks whether to pass
        // them (ShowGameArgs, Valheim's full-screen switch, 22.11.2026).
        let valheim = [Entry(executable: "valheim.app")]
        func way(_ entries: [Entry], _ arguments: String) -> SteamProgram.MacHandOver { SteamProgram.macHandOver(entries, arguments: arguments) }
        check(way(valheim, "") == .run, "one option, no arguments: steam://run as before (no question, twice on 22.11.)")
        check(way(valheim, "-screen-fullscreen 1") == .applaunch, "one option with the full-screen switch: -applaunch, not steam://run//…")
        check(way(valheim, "-force-metal") == .applaunch, "the player's own arguments: the same")
        check(way(drawful, "") == .launch("Option2"), "several options, no arguments: Steam's first by its type, as before")
        check(way(drawful, "-condebug") == .applaunch, "several options with arguments: -applaunch, as before")
        check(way(untyped, "") == .applaunch && way(untyped, "-screen-fullscreen 1") == .applaunch,
              "several options steam://launch has no name for: -applaunch, with or without the switch")
        check(way([], "") == .run && way([], "-screen-fullscreen 1") == .applaunch, "appinfo not read: steam://run, arguments by -applaunch")
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(model.contains("SteamProgram.macHandOver(macLaunch, arguments: withScreen)")
              && model.contains("MacSteam.applaunch(appID, arguments: handed)")
              && model.contains("?? Launcher.splitArguments(withScreen)"),
              "the Mac start goes by it, and hands -applaunch the switch too")
        check(!SteamProgram.macNeedsApplaunch(Array(untyped.prefix(1)), hasArguments: true), "one option: Steam doesn't ask")
        check(!SteamProgram.macNeedsApplaunch([untyped[0], Entry(executable: "Beta.app", type: "none", betaKey: "beta")], hasArguments: false),
              "an option only for a beta branch doesn't count")
        check(SteamProgram.macLaunchType(Array(drawful.prefix(1))) == nil, "one option: Steam doesn't ask, steam://run as before")
        check(SteamProgram.macLaunchType([drawful[0], drawful[2]]) == nil, "an option only for a beta branch doesn't count")
        check(SteamProgram.macLaunchType([Entry(executable: "Game.app", type: "default"), drawful[1]]) == nil,
              "a default option has no name steam://launch takes: steam://run as before")
        check(SteamProgram.macLaunchType([Entry(executable: "A.app", type: "option1"), drawful[1]]) == nil,
              "two options of the same type: Steam would take either, so it asks as before")
    }

    static func route(_ appID: Int, _ dir: URL, _ layer: GraphicsLayer = .dxmt, chosen: String = "", profile: String? = nil)
        -> SteamProgram.Route {
        SteamProgram.route(entries: entries(appID), installDir: dir, layer: layer, chosen: chosen, profile: profile)
    }

    static func routes() {
        let rlDir = folder("rocketleague", ["Binaries/Win64/RocketLeague.exe", "Binaries/Win64/RocketLeague_EAC.exe"])
        let withoutEAC = SteamProgram.Route.option(type: "Option1", executable: "Binaries/Win64/RocketLeague.exe")
        check(route(rocketLeague, rlDir) == withoutEAC, "Rocket League: Steam's option without anti-cheat: \(route(rocketLeague, rlDir))")
        check(route(rocketLeague, rlDir, .d3dmetal) == withoutEAC, "on any layer")
        check(route(rocketLeague, common.appendingPathComponent("gone")) == withoutEAC, "Steam's own option needs no check of the folder")
        check(route(rocketLeague, rlDir, chosen: "Binaries/Win64/RocketLeague_EAC.exe") == .standard,
              "the player picks the one with anti-cheat: Steam's default")
        check(SteamProgram.url(appID: rocketLeague, type: "Option1") == "steam://launch/252950/Option1", "steam://launch/<id>/<type>")

        let sevenDir = folder("7 Days To Die", ["7dLauncher.exe", "7DaysToDie.exe"])
        check(route(sevenDays, sevenDir) == .standard, "7 Days to Die: -applaunch with its arguments, as before")

        let controlDir = folder("Control", ["Control.exe", "Control_DX11.exe", "Control_DX12.exe"])
        check(route(control, controlDir) == .standard, "Control on DXMT: Steam's program")
        check(route(control, controlDir, .d3dmetal) == .program("Control_DX12.exe"), "on D3DMetal its DirectX 12 program")
        check(route(control, controlDir, chosen: "Control_DX11.exe") == .program("Control_DX11.exe"), "the options' pick")
        check(route(control, controlDir, .d3dmetal, chosen: "Control.exe") == .standard, "picking Steam's own beats D3DMetal's")
        check(route(control, controlDir, .dxvk, profile: "Control_DX12.exe") == .program("Control_DX12.exe"), "a profile's program")
        check(route(control, controlDir, chosen: "../rocketleague/Binaries/Win64/RocketLeague.exe") == .standard,
              "a pick outside the game folder counts as none")
        check(route(control, controlDir, chosen: "Control_DX10.exe") == .standard, "a pick that isn't there counts as none")

        let cyberDir = folder("Cyberpunk 2077", ["redprelauncher.exe", "bin/x64/Cyberpunk2077.exe"])
        check(route(cyberpunk, cyberDir, chosen: "bin\\x64\\Cyberpunk2077.exe") == .program("bin/x64/Cyberpunk2077.exe"),
              "Cyberpunk's game without its launcher: the option for a beta branch isn't Steam's way to it")

        let twinDir = folder("Twin", ["Game.exe", "Game_DX12.exe", "Game_Vulkan.exe"])
        check(route(twin, twinDir, chosen: "Game_DX12.exe") == .program("Game_DX12.exe"),
              "two options of one type: Steam would take the first, so the LaunchOptions")
        check(route(twin, twinDir, chosen: "Game.exe") == .standard, "Steam's default picked: -applaunch")

        // The convenience a start uses: the game's own Steam and folder.
        let bottle = Bottle(name: "Nightforge", url: temp, isBuiltIn: true)
        let game = Game(appID: control, name: "Control", bottle: bottle, steamRoot: steam, steamExeWindowsPath: "C:\\steam.exe",
                        installDir: controlDir, sizeOnDisk: 0)
        var options = GameOptions()
        options.program = "Control_DX11.exe"
        check(SteamProgram.route(game, layer: .dxmt, options: options, profile: nil) == .program("Control_DX11.exe"),
              "a Game's start reads its Steam's catalog")
    }

    static func launchOptionsValue() {
        let dir = common.appendingPathComponent("Control", isDirectory: true)
        let value = SteamProgram.launchOptions(.program("Control_DX12.exe"), installDir: dir)
        check(value == "\"" + Engine.windowsPath(of: dir.appendingPathComponent("Control_DX12.exe")) + "\" %command%",
              "the program's Windows path before Steam's command: \(value ?? "nil")")
        check(value?.hasPrefix("\"Z:\\") == true && value?.contains("/") == false, "a Windows path (here outside the prefix: Z:)")
        check(SteamProgram.launchOptions(.standard, installDir: dir) == nil
              && SteamProgram.launchOptions(.option(type: "Option1", executable: "a.exe"), installDir: dir) == nil,
              "no LaunchOptions for Steam's own options")
        // Variables for this game alone (GameStarter): before Steam's command, and before another program.
        let starter = "\"C:\\Program Files\\Nightforge\\game-start.exe\" SteamDeck=1 WINE=1 -- "
        let own = ["WINE": "1", "SteamDeck": "1"]
        check(SteamProgram.launchOptions(.standard, installDir: dir, variables: own) == starter + "%command%",
              "Nightforge's starter, the variables in order, Steam's command: \(SteamProgram.launchOptions(.standard, installDir: dir, variables: own) ?? "nil")")
        check(SteamProgram.launchOptions(.program("Control_DX12.exe"), installDir: dir, variables: own) == starter + (value ?? "nil"), "with another program as well")
        for odd in [["A B": "1"], ["A": "1 2"], ["A": "\"1\""], ["A": ""], [:]] {
            check(GameStarter.words(odd) == nil, "nothing in it that Steam or Windows would take apart: \(odd)")
        }
        let line = "\t\"LaunchOptions\"\t\t" + (try! String(data: JSONEncoder().encode([starter + "%command%"]), encoding: .utf8)!).dropFirst().dropLast()
        let set = SteamProgram.edited("\"UserLocalConfigStore\"\n{\n}\n", appID: control, value: starter + "%command%", ours: [])
        check(set?.contains(line.trimmingCharacters(in: .whitespaces)) == true, "quoted for Steam's file: \(set ?? "nil")")

        // Its place in the Windows environment: put there once, a newer build over it, and none without the program.
        let source = temp.appendingPathComponent("game-start.exe"), place = temp.appendingPathComponent("drive/Program Files/Nightforge/game-start.exe")
        check(!GameStarter.install(nil, at: place), "a build without it")
        try! Data("one".utf8).write(to: source)
        check(GameStarter.install(source, at: place) && (try? Data(contentsOf: place)) == Data("one".utf8), "put in place")
        try! Data("two".utf8).write(to: source)
        check(GameStarter.install(source, at: place) && (try? Data(contentsOf: place)) == Data("two".utf8), "a newer build over it")
        check((try? FileManager.default.contentsOfDirectory(atPath: place.deletingLastPathComponent().path)) == ["game-start.exe"], "nothing left beside it")
    }

    // A localconfig.vdf as Steam writes it (cut down): JSON values with escaped quotes and
    // backslashes, a game with the player's own LaunchOptions.
    static let localconfig = """
        "UserLocalConfigStore"
        {
        \t"Broadcast"
        \t{
        \t\t"Permissions"\t\t"1"
        \t}
        \t"Software"
        \t{
        \t\t"Valve"
        \t\t{
        \t\t\t"Steam"
        \t\t\t{
        \t\t\t\t"apps"
        \t\t\t\t{
        \t\t\t\t\t"870780"
        \t\t\t\t\t{
        \t\t\t\t\t\t"LastPlayed"\t\t"1761900000"
        \t\t\t\t\t\t"Playtime"\t\t"42"
        \t\t\t\t\t}
        \t\t\t\t\t"251570"
        \t\t\t\t\t{
        \t\t\t\t\t\t"LaunchOptions"\t\t"-novid"
        \t\t\t\t\t}
        \t\t\t\t}
        \t\t\t\t"FriendsUI"\t\t"{\\"bSignIntoFriends\\":true}"
        \t\t\t}
        \t\t}
        \t}
        \t"WebStorage"
        \t{
        \t\t"Key"\t\t"{\\"path\\":\\"C:\\\\\\\\Games\\"}"
        \t}
        }

        """

    static let value = #""C:\Program Files (x86)\Steam\steamapps\common\Control\Control_DX12.exe" %command%"#

    static func launchOptions(_ text: String?, _ appID: Int) -> String? {
        VDF.parse(text ?? "")?["UserLocalConfigStore"]?["Software"]?["Valve"]?["Steam"]?["apps"]?[String(appID)]?["LaunchOptions"]?.string
    }

    static func editing() {
        check(launchOptions(localconfig, sevenDays) == "-novid", "the sample reads as Steam's")
        // A game Steam has an entry for: the line goes in first thing after its brace.
        let set = SteamProgram.edited(localconfig, appID: control, value: value, ours: [])
        check(launchOptions(set, control) == value, "set, quotes and backslashes as written: \(launchOptions(set, control) ?? "nil")")
        let line = "\n\t\t\t\t\t\t\"LaunchOptions\"\t\t\"\\\"C:\\\\Program Files (x86)\\\\Steam\\\\steamapps\\\\common\\\\Control\\\\Control_DX12.exe\\\" %command%\""
        check(set?.replacingOccurrences(of: line, with: "") == localconfig, "the rest exactly as Steam wrote it")
        check(set?.contains("\t\t\t\t\t{" + line + "\n\t\t\t\t\t\t\"LastPlayed\"") == true, "indented as Steam's own lines")
        check(launchOptions(set, sevenDays) == "-novid", "the other game's stay")
        check(SteamProgram.edited(set ?? "", appID: control, value: value, ours: [value]) == nil, "the same again: no change")
        let other = value.replacingOccurrences(of: "DX12", with: "DX11")
        let replaced = SteamProgram.edited(set ?? "", appID: control, value: other, ours: [value])
        check(launchOptions(replaced, control) == other && replaced?.components(separatedBy: "LaunchOptions").count == 3,
              "Nightforge's own replaced in place")
        check(SteamProgram.edited(replaced ?? "", appID: control, value: nil, ours: [other]) == localconfig, "and taken away: Steam's file as it was")
        check(SteamProgram.edited(localconfig, appID: control, value: nil, ours: [value]) == nil, "nothing of Nightforge's: nothing to take away")

        // The player's own stay, whatever Nightforge wants.
        check(SteamProgram.edited(localconfig, appID: sevenDays, value: value, ours: [value]) == nil, "the player's own LaunchOptions aren't replaced")
        check(SteamProgram.edited(localconfig, appID: sevenDays, value: nil, ours: [value]) == nil, "nor taken away")
        // A player's script extender loader has the very form Nightforge writes (review M4): it's theirs unless
        // Nightforge wrote exactly that value itself.
        let loader = #""C:\Games\Skyrim Special Edition\skse64_loader.exe" %command%"#
        let withLoader = SteamProgram.edited(localconfig, appID: control, value: loader, ours: [])
        check(launchOptions(withLoader, control) == loader, "(the player's loader, set as a player would)")
        check(SteamProgram.edited(withLoader ?? "", appID: control, value: nil, ours: [value]) == nil,
              "a player's loader isn't taken away for Nightforge's own")
        check(SteamProgram.edited(withLoader ?? "", appID: control, value: value, ours: [value, other]) == nil,
              "nor replaced by Nightforge's program")
        check(SteamProgram.edited(withLoader ?? "", appID: control, value: nil, ours: [loader]) == localconfig,
              "a value Nightforge wrote itself is its own, whatever it says")
        let empty = localconfig.replacingOccurrences(of: "\"-novid\"", with: "\"\"")
        check(launchOptions(SteamProgram.edited(empty, appID: sevenDays, value: value, ours: []), sevenDays) == value,
              "empty LaunchOptions are no one's")

        // A game Steam has no entry for yet, and an account that has played nothing.
        let added = SteamProgram.edited(localconfig, appID: rocketLeague, value: value, ours: [])
        check(launchOptions(added, rocketLeague) == value, "a new entry under apps")
        check(launchOptions(added, sevenDays) == "-novid" && VDF.parse(added ?? "")?["UserLocalConfigStore"]?["Software"]?["Valve"]?["Steam"]?["apps"]?["870780"]?["Playtime"]?.string == "42",
              "the other entries intact")
        let gone = SteamProgram.edited(added ?? "", appID: rocketLeague, value: nil, ours: [value])
        check(gone != nil && launchOptions(gone, rocketLeague) == nil
              && VDF.parse(gone ?? "")?["UserLocalConfigStore"]?["Software"]?["Valve"]?["Steam"]?["apps"]?[String(rocketLeague)] != nil,
              "taken away again, its entry stays (as Steam keeps them)")
        let noApps = """
            "UserLocalConfigStore"
            {
            \t"Software"
            \t{
            \t\t"Valve"
            \t\t{
            \t\t\t"Steam"
            \t\t\t{
            \t\t\t\t"FriendsUI"\t\t"1"
            \t\t\t}
            \t\t}
            \t}
            }

            """
        check(launchOptions(SteamProgram.edited(noApps, appID: control, value: value, ours: []), control) == value, "no apps yet: made")
        let bare = "\"UserLocalConfigStore\"\n{\n\t\"Broadcast\"\t\t\"1\"\n}\n"
        let fromBare = SteamProgram.edited(bare, appID: control, value: value, ours: [])
        check(launchOptions(fromBare, control) == value, "only the root: every level made")
        check(VDF.parse(fromBare ?? "")?["UserLocalConfigStore"]?["Broadcast"]?.string == "1", "beside what was there")

        // Windows line ends, as Steam on Windows may write them.
        let crlf = localconfig.replacingOccurrences(of: "\n", with: "\r\n")
        let crlfSet = SteamProgram.edited(crlf, appID: control, value: value, ours: [])
        check(launchOptions(crlfSet, control) == value && crlfSet?.contains("{\r\n\t\t\t\t\t\t\"LaunchOptions\"") == true,
              "CRLF: its own line ends")
        check(SteamProgram.edited(crlfSet ?? "", appID: control, value: nil, ours: [value]) == crlf, "and away again, as it was")

        // Not a localconfig.vdf: left alone.
        check(SteamProgram.edited(String(localconfig.prefix(200)), appID: control, value: value, ours: []) == nil, "cut off: left alone")
        check(SteamProgram.edited("not a config", appID: control, value: value, ours: []) == nil, "not KeyValues: left alone")
        check(SteamProgram.edited("\"InstallConfigStore\"\n{\n}\n", appID: control, value: value, ours: []) == nil, "another file: left alone")
        check(SteamProgram.edited("", appID: control, value: value, ours: []) == nil, "empty: left alone")
    }

    static func accounts() {
        // Two accounts signed in to this Steam; the second set its own LaunchOptions for Control.
        let first = steam.appendingPathComponent("userdata/111/config/localconfig.vdf")
        let second = steam.appendingPathComponent("userdata/222/config/localconfig.vdf")
        let own = localconfig.replacingOccurrences(of: "\"Playtime\"\t\t\"42\"", with: "\"Playtime\"\t\t\"42\"\n\t\t\t\t\t\t\"LaunchOptions\"\t\t\"-windowed\"")
        for (file, text) in [(first, localconfig), (second, own)] {
            try? fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? text.write(to: file, atomically: true, encoding: .utf8)
        }
        try? fm.createDirectory(at: steam.appendingPathComponent("userdata/333"), withIntermediateDirectories: true)  // no config yet
        func read(_ file: URL) -> String { (try? String(contentsOf: file, encoding: .utf8)) ?? "" }
        // What Nightforge wrote, in the test's own folder; Steam counts as down unless a check says otherwise.
        let record = temp.appendingPathComponent("support/launchoptions-written.json")
        var notes: [String] = []
        func apply(down: Bool = true) {
            SteamProgram.apply(steamRoot: steam, record: record, isDown: { down }, log: { notes.append($0) })
        }
        let backup = first.appendingPathExtension("nightforge-backup")

        check(SteamProgram.prepare(appID: control, value: value, steamRoot: steam, record: record), "a new program: Steam has to restart")
        check(read(first) == localconfig, "prepare writes nothing (Steam may be running)")
        apply(down: false)
        check(read(first) == localconfig && !fm.fileExists(atPath: record.path) && !fm.fileExists(atPath: backup.path)
              && notes.count == 1, "not certain that Steam is down: nothing written, and the log says why: \(notes)")
        apply()
        check(launchOptions(read(first), control) == value, "written with Steam down")
        check(read(backup) == localconfig, "the account's file as it was, beside it before the first change")
        check(!fm.fileExists(atPath: second.appendingPathExtension("nightforge-backup").path), "an account left alone gets no copy")
        check(SteamProgram.written(record) == [control: [value]], "and noted as Nightforge's: \(SteamProgram.written(record))")
        check(read(second) == own, "the account with its own LaunchOptions: untouched")
        check(!fm.fileExists(atPath: steam.appendingPathComponent("userdata/333/config/localconfig.vdf").path),
              "an account without a config gets none")
        check(!SteamProgram.prepare(appID: control, value: value, steamRoot: steam, record: record), "the same again: no restart")
        apply()
        check(launchOptions(read(first), control) == value && read(second) == own, "applying again changes nothing")

        let other = value.replacingOccurrences(of: "DX12", with: "DX11")
        check(SteamProgram.prepare(appID: control, value: other, steamRoot: steam, record: record), "another program: a restart")
        apply()
        check(launchOptions(read(first), control) == other && SteamProgram.written(record) == [control: [other]],
              "Nightforge's own replaced, and only the new value kept as its own")
        check(read(backup) == localconfig, "the copy stays the one from before the first change")

        check(SteamProgram.prepare(appID: control, value: nil, steamRoot: steam, record: record), "back to Steam's program: a restart")
        apply()
        check(read(first) == localconfig && read(second) == own, "Nightforge's LaunchOptions gone, the player's kept")
        check(SteamProgram.written(record).isEmpty, "nothing of Nightforge's left to know")
        check(!SteamProgram.prepare(appID: control, value: nil, steamRoot: steam, record: record), "and then nothing more to do")

        // A player's loader in the first account later on: Nightforge neither replaces nor removes it.
        let loader = #""C:\Games\SkyrimSE\skse64_loader.exe" %command%"#
        try? (SteamProgram.edited(localconfig, appID: control, value: loader, ours: []) ?? "").write(to: first, atomically: true, encoding: .utf8)
        check(!SteamProgram.prepare(appID: control, value: value, steamRoot: steam, record: record)
              && !SteamProgram.prepare(appID: control, value: nil, steamRoot: steam, record: record),
              "a player's loader of the same form: no restart for it")
        apply()
        check(launchOptions(read(first), control) == loader, "and it stays")
        check(SteamProgram.written(record).isEmpty, "…and what Nightforge wanted for it was never noted as its own: \(SteamProgram.written(record))")
        try? localconfig.write(to: first, atomically: true, encoding: .utf8)

        // Every write fails (extra review, item 4): what was noted beforehand is taken back out of the record, so a
        // line the player puts there later, the same by chance, is never taken for Nightforge's.
        let folderOfFirst = first.deletingLastPathComponent()
        _ = SteamProgram.prepare(appID: control, value: value, steamRoot: steam, record: record)
        try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folderOfFirst.path)
        apply()
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folderOfFirst.path)
        check(read(first) == localconfig && SteamProgram.written(record).isEmpty,
              "no write took: the file as it was, and nothing noted as Nightforge's: \(SteamProgram.written(record))")
        let playersOwn = SteamProgram.edited(localconfig, appID: control, value: value, ours: []) ?? ""
        try? playersOwn.write(to: first, atomically: true, encoding: .utf8)
        _ = SteamProgram.prepare(appID: control, value: nil, steamRoot: steam, record: record)
        apply()
        check(read(first) == playersOwn, "the player's identical line is left alone when the route goes back")
        check(SteamProgram.written(record).isEmpty, "…and the same line there already was never claimed either")

        // And when it works, it is claimed: the run after a failed one.
        try? localconfig.write(to: first, atomically: true, encoding: .utf8)
        _ = SteamProgram.prepare(appID: control, value: value, steamRoot: steam, record: record)
        apply()
        check(launchOptions(read(first), control) == value && SteamProgram.written(record) == [control: [value]],
              "a write that took is Nightforge's: \(SteamProgram.written(record))")
    }

    /// The launch option chosen on a game's page (SteamLaunchChoice; Thomas' decision of 23.11.2026, 19:37: no question before
    /// a start): which options Nightforge can start without Steam's question, by the ways Steam's files and Nightforge's starts
    /// prove; the choice kept per game – never in a real Steam's files, and in the test's own defaults folder, which run.sh
    /// removes.
    static func launchChoices() {
        typealias C = SteamLaunchChoice
        func ways(_ entries: [SteamCatalog.LaunchEntry]) -> [C.Way] { C.choices(entries).map(\.way) }
        func mac(_ appID: Int) -> [SteamCatalog.LaunchEntry] { SteamCatalog.macLaunchEntries(appID: appID, steamRoot: steam) }
        let bench = entries(benchmark)
        check(ways(bench) == [.first, .firstWith(["-saferender"])],
              "Wukong's benchmark: Steam's first, and the same program with -saferender after it: \(ways(bench))")
        check(ways(entries(oxyRail)) == [.first, .type("Option2")], "OxyRail: Steam's first, and the repair launch by its own type")
        check(ways(entries(drawful)).isEmpty, "Drawful 2 (Windows): both Megapicker options share Option1 and start other programs – no proven way, no question")
        check(ways(mac(drawful)).isEmpty, "Drawful 2 (Mac): the same")
        check(ways(entries(overwatch)).isEmpty, "Overwatch: its other options are for beta branches only (BetaKey) – nothing to ask")
        check(ways(mac(zomboid)) == [.first, .firstWith(["-safemode"])], "Project Zomboid on the Mac: compatibility mode by its arguments")
        check(ways(entries(zomboid)) == [.first, .firstWith(["-safemode"])],
              "Project Zomboid in Windows: the .bat (another program, no type) is left out, the rest is there")
        check(ways(entries(twin)).isEmpty, "two programs sharing a type, besides the first: none of them proven")
        check(ways(entries(withDLC)).isEmpty, "an option only with a DLC: whether Steam offers it isn't known – no question at all")
        check(ways(entries(otherFolder)).isEmpty, "the same program in another folder isn't Steam's first with arguments")
        check(ways(entries(control)).isEmpty && ways([]).isEmpty, "one option, or none: nothing to ask")
        let seven = entries(sevenDays)
        check(ways(seven) == [.first, .firstWith(["-forceeac", "off"])], "7 Days to Die: -show-launcher comes before -from-steam, so it's left out")
        check(C.steered(seven, program: "", profileExecutable: nil, profileArguments: []),
              "… and Nightforge steers it already (the option without EAC): no question")
        check(C.steered(entries(rocketLeague), program: "", profileExecutable: nil, profileArguments: []), "Rocket League: the same")
        check(!C.steered(bench, program: "", profileExecutable: nil, profileArguments: []), "the benchmark: nothing steers it, the page offers the choice")
        check(C.steered(bench, program: "b1_benchmark.exe", profileExecutable: nil, profileArguments: [])
              && C.steered(bench, program: "", profileExecutable: "Other.exe", profileArguments: [])
              && C.steered(bench, program: "", profileExecutable: nil, profileArguments: ["-dx11"]),
              "a program picked in the options, a profile's program or its arguments: Nightforge steers, the page offers no choice")

        // The names in the sheet.
        let choices = C.choices(bench)
        check(C.label(choices[0].entry, game: "Benchmark", german: true) == "Benchmark starten", "Steam's German name where it has one")
        check(C.label(choices[0].entry, game: "Benchmark", german: false) == "Run Benchmark Tool", "its English one otherwise")
        check(C.label(choices[1].entry, game: "Benchmark", german: true) == "Run Benchmark Tool (Compatibility Mode)", "English when there's no German one")
        check(C.label(C.choices(mac(zomboid))[0].entry, game: "Project Zomboid", german: true) == "Project Zomboid",
              "an option without a name: the game's, as Steam says \"Play …\"")

        // Without a choice: Steam's first, silently, as always.
        let defaults = TestDefaults.suite("launch-choice")
        check(C.remembered(appID: benchmark, steam: .windows, defaults: defaults) == nil, "nothing on file at first")
        check(C.wayForStart(bench, steered: false, remembered: nil) == nil, "no choice: the start goes as it always did")
        check(!C.keepsChoice(choices[0]) && C.keepsChoice(choices[1]), "Steam's first chosen is kept as no choice at all")
        C.remember(choices[1], label: "Run Benchmark Tool (Compatibility Mode)", appID: benchmark, steam: .windows, defaults: defaults)
        let kept = C.remembered(appID: benchmark, steam: .windows, defaults: defaults)
        check(kept?.label == "Run Benchmark Tool (Compatibility Mode)", "kept with its name, for the game's page")
        check(C.pick(choices, remembered: kept) == choices[1], "the choice on file is found among today's")
        check(C.wayForStart(bench, steered: false, remembered: kept) == .firstWith(["-saferender"]), "and the start goes its way")
        check(C.wayForStart(bench, steered: true, remembered: kept) == nil, "unless Nightforge steers the start: then not")
        check(C.remembered(appID: benchmark, steam: .mac, defaults: defaults) == nil
              && C.remembered(appID: oxyRail, steam: .windows, defaults: defaults) == nil, "per game and per Steam")
        var updated = bench
        updated[1].arguments = "-saferender -nohdr"
        updated.append(SteamCatalog.LaunchEntry(executable: "b1_benchmark.exe", arguments: "-dx11", type: ""))
        check(C.pick(C.choices(updated), remembered: kept) == nil && C.wayForStart(updated, steered: false, remembered: kept) == nil,
              "an update changed the option on file: Steam's first again, nobody asked")
        var moved = bench
        moved.append(SteamCatalog.LaunchEntry(executable: "b1_benchmark.exe", arguments: "-dx11", type: ""))
        check(C.pick(C.choices(moved), remembered: kept) == C.choices(moved)[1], "a new option beside it: the one on file still counts")
        C.remember(C.choices(entries(oxyRail))[1], label: "Repair", appID: oxyRail, steam: .windows, defaults: defaults)
        C.forget(appID: benchmark, steam: .windows, defaults: defaults)
        check(C.remembered(appID: benchmark, steam: .windows, defaults: defaults) == nil, "Steam's first chosen again: nothing on file")
        check(C.remembered(appID: oxyRail, steam: .windows, defaults: defaults)?.label == "Repair", "another game's choice stays")
        C.forget(appID: benchmark, steam: .windows, defaults: defaults)
        check(C.remembered(appID: oxyRail, steam: .windows, defaults: defaults) != nil, "forgetting twice changes nothing")

        // The ways reach the starts (source read: no Steam is started here).
        let launcher = (try? String(contentsOfFile: "Sources/Nightforge/Launcher.swift", encoding: .utf8)) ?? ""
        check(launcher.contains("case .firstWith(let extra)?:") && launcher.contains("+ extra + gameArguments"),
              "Windows Steam: -applaunch with the chosen option's arguments before Nightforge's")
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(model.contains("remembered: SteamLaunchChoice.remembered(appID: appID, steam: .mac)") && model.contains("MacSteam.applaunch(appID, arguments: handed)"),
              "Steam for Mac: the chosen way too")
        check(!model.contains("askLaunchOption") && !model.contains("launchOptionChecked"), "Play asks nothing before a start (19:37)")

        // SP2 (audit 0.4): steam://launch/<id>/<type> passes no arguments, so a start that has its own doesn't go by the type.
        let byType = C.keepsArguments(.type("Option1"), arguments: ["-dx11"])
        check(byType.way == nil && byType.dropped == "Option1", "the type with the way's -dx11: Steam's first, and why")
        check(C.keepsArguments(.type("Option1"), arguments: []).way == .type("Option1"), "without arguments the type stays")
        check(C.keepsArguments(.firstWith(["-safe"]), arguments: ["-dx11"]).way == .firstWith(["-safe"])
              && C.keepsArguments(.firstWith(["-safe"]), arguments: ["-dx11"]).dropped == nil, "-applaunch carries them: stays")
        check(C.keepsArguments(.first, arguments: ["-dx11"]).way == .first && C.keepsArguments(nil, arguments: ["-x"]).way == nil,
              "Steam's first and no choice as they were")
        // The type starting another program than Steam's first: a line for measuring, with both names and the graphics way.
        let twoPrograms = [SteamCatalog.LaunchEntry(executable: #"bin\game_dx11.exe"#),
                           SteamCatalog.LaunchEntry(executable: "bin/Game_DX12.exe", type: "option1")]
        let other = C.otherProgram(type: "Option1", in: twoPrograms)
        check(other?.chosen == "Game_DX12.exe" && other?.first == "game_dx11.exe", "another program: both names (\(String(describing: other)))")
        let sameProgram = [SteamCatalog.LaunchEntry(executable: "Game.exe"),
                           SteamCatalog.LaunchEntry(executable: "game.exe", arguments: "-safe", type: "safemode")]
        check(C.otherProgram(type: "SafeMode", in: sameProgram) == nil && C.otherProgram(type: "Option2", in: twoPrograms) == nil,
              "the same program, or no such option: no line")
        check(model.contains("if handOver || chosenArguments != nil {"), "a resend of the Mac start keeps the chosen arguments (SP3)")
        check(launcher.contains("SteamLaunchChoice.otherProgram(type: type, in:") && launcher.contains("the graphics way \\(layer.rawValue)"),
              "the start by type writes it")
        check(launcher.contains("let kept = SteamLaunchChoice.keepsArguments(chosen, arguments: gameArguments)")
              && launcher.contains("switch kept.way {") && launcher.contains("if let dropped = kept.dropped {"),
              "Windows Steam: after all of the start's arguments are known, with a line in the log")
        check(model.contains("SteamLaunchChoice.keepsArguments(chosen, arguments: Launcher.splitArguments(arguments)).dropped")
              && model.contains("chosenType = nil"), "Steam for Mac: the player's own arguments the same")
        let flow = (try? String(contentsOfFile: "Sources/Nightforge/SteamLaunchChoiceFlow.swift", encoding: .utf8)) ?? ""
        check(!flow.contains("launch("), "choosing on the page starts nothing")
    }

    static func steamCommands() {
        let url: Substring = #"[2026-11-03 01:00:00] ExecCommandLine: ""C:\Program Files (x86)\Steam\steam.exe" -silent steam://launch/252950/Option1""#
        check(SteamCommands.isLaunch(url, appID: rocketLeague), "Steam took the start of its own launch option")
        check(!SteamCommands.isLaunch(url, appID: 25295), "not another game's")
        let applaunch: Substring = #"[2026-11-03 01:00:00] ExecCommandLine: ""C:\Program Files (x86)\Steam\steam.exe" -silent -applaunch 870780""#
        check(SteamCommands.isLaunch(applaunch, appID: control), "-applaunch as before")
    }
}

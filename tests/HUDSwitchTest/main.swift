// The performance HUD switched while a game runs (HUDSwitch): which way shows it at once, the controller menu's card,
// where the switch is kept, the game's environment, and the ask against DXMT's own code (standin.c, nightforge_hud.h
// out of engine/patches/dxmt-0.80-hud-toggle.patch). tests/HUDSwitchTest/run.sh
import Foundation
import notify

@main
struct HUDSwitchTest {
    @MainActor static var failures = 0
    @MainActor static var said: [String] = []

    @MainActor static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    @MainActor static func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    /// Waits for a stand-in to say something new; nil after `seconds`.
    @MainActor static func next(within seconds: Double) async -> String? {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if !said.isEmpty { return said.removeFirst() }
            await wait(0.02)
        }
        return nil
    }

    // MARK: - Which way shows it at once

    @MainActor static func rules() {
        let shownDXMT = HUDSwitch.start(shown: true, graphics: .dxmt, handsOff: false, dxmtListens: true)
        check(shownDXMT.live, "started with the HUD on DXMT whose winemetal listens: at once")
        check(!HUDSwitch.start(shown: false, graphics: .dxmt, handsOff: false, dxmtListens: true).live,
              "started without the HUD: Metal never loaded it, so not at once")
        check(!HUDSwitch.start(shown: true, graphics: .dxmt, handsOff: false, dxmtListens: false).live,
              "a graphics package from before the patch: not at once")
        check(!HUDSwitch.start(shown: true, graphics: .dxmt, handsOff: true, dxmtListens: true).live,
              "a game with an anti-cheat is never asked while it runs")
        for way in [GraphicsLayer.d3dmetal, .dxvk, .wined3d, .automatic] {
            check(!HUDSwitch.start(shown: true, graphics: way, handsOff: false, dxmtListens: true).live,
                  "\(way.rawValue): no code of ours on its layer, not at once")
        }

        func reach(_ platform: Platform?, builtIn: Bool = true, mac: Bool = false, _ graphics: GraphicsLayer?,
                   handsOff: Bool = false, start: HUDSwitch.Start? = nil) -> HUDSwitch.Reach {
            HUDSwitch.reach(platform: platform, builtIn: builtIn, reachesMac: mac, graphics: graphics, handsOff: handsOff, start: start)
        }
        check(reach(.windows, .dxmt, start: shownDXMT) == .live, "DXMT, started with the HUD: at once")
        check(reach(.windows, .dxmt, start: HUDSwitch.Start(shown: false, live: false)) == .nextStart, "DXMT without it: next start")
        check(reach(.windows, .dxmt, start: nil) == .nextStart, "nothing noted at the start: next start, never a promise")
        check(reach(.windows, .d3dmetal, start: shownDXMT) == .nextStart && reach(.windows, .dxvk, start: shownDXMT) == .nextStart,
              "D3DMetal and DXVK: next start")
        check(reach(.windows, .wined3d) == .none, "WineD3D draws with OpenGL, the HUD shows nothing: no card")
        check(reach(.windows, .dxmt, handsOff: true, start: shownDXMT) == .handsOff, "an anti-cheat: next start, and the card says why")
        check(reach(.windows, .d3dmetal, handsOff: true) == .handsOff, "… on any way")
        check(reach(.windows, builtIn: false, nil) == .nextStart, "a game in a CrossOver bottle: its own option, next start")
        check(reach(.mac, mac: true, nil) == .nextStart, "a Mac version Nightforge starts: Apple's default, read at its start")
        check(reach(.mac, mac: false, nil) == .none, "one its own client starts (Battle.net): no card")
        check(reach(nil, .dxmt) == .none, "no game known: nothing")

        check(HUDSwitch.availability(.live) == .ready, "at once: no sentence under the card")
        check(HUDSwitch.availability(.nextStart) == .nextStart(L10n.t("Applies from the next start.")),
              "next start: the frame rate's sentence")
        if case .nextStart(let why) = HUDSwitch.availability(.handsOff) {
            check(why.split(separator: ".").count == 1 && why.count < 60, "anti-cheat: one short sentence (\(why))")
        } else {
            check(false, "anti-cheat: the card stays and says why")
        }
        check(HUDSwitch.availability(.none) == .hidden, "nothing to show: no card")

        let card = HUDSwitch.card(platform: .windows, builtIn: true, reachesMac: false, graphics: .dxmt, handsOff: false,
                                  start: shownDXMT, kept: false)
        check(card == OverlayHUD(shown: false, reach: .live), "the card shows the switch as it's kept, hidden live a moment ago")
        check(HUDSwitch.card(platform: .windows, builtIn: true, reachesMac: false, graphics: .wined3d, handsOff: false,
                             start: nil, kept: true) == nil, "WineD3D: no card")
        check(HUDSwitch.state(shown: true) == 1 && HUDSwitch.state(shown: false) == 2, "1 shows, 2 hides, as nightforge_hud_wanted reads it")
    }

    // MARK: - The controller menu's card

    @MainActor static func card() {
        var context = OverlayContext(stillness: .paused)
        context.platform = .windows
        context.graphics = .dxmt
        context.volume = SystemVolume.State(volume: 0.5, muted: false, canMute: true)
        context.screenRecording = true
        check(!OverlayTiles.visible(in: context).map(\.id).contains("hud"), "no HUD known: no card, the leaf as before")
        context.hud = OverlayHUD(shown: true, reach: .live)
        check(OverlayTiles.visible(in: context).map(\.id) == ["clock", "session", "volume", "frames", "hud", "shot"],
              "the HUD's card under the frame rate: \(OverlayTiles.visible(in: context).map(\.id))")
        check(OverlayTiles.stops(in: context) == ["overlay.volume", "overlay.frames", "overlay.hud", "overlay.shot"],
              "the pad stops on it, top to bottom")
        check(OverlayTiles.summary(in: context).contains("hud,") && !OverlayTiles.summary(in: context).contains("hud (next start)"),
              "wine.log: at once")
        context.hud?.reach = .handsOff
        check(OverlayTiles.summary(in: context).contains("hud (next start)") && OverlayTiles.stops(in: context).contains("overlay.hud"),
              "an anti-cheat: the card stays, from the next start, still reached by the pad")
        // Without an open overlay nothing is switched, asked or kept.
        GameOverlay.setHUD(false)
        check(!GameOverlay.isOpen, "the overlay isn't open here")
    }

    // MARK: - Where it's kept, and the game's environment

    @MainActor static func kept() {
        func game(_ platform: Platform, builtIn: Bool) -> Game {
            var game = Game(gameID: .steam(4_242_424), name: "x", bottle: Bottle(name: "x", url: URL(fileURLWithPath: "/tmp"), isBuiltIn: builtIn),
                            steamRoot: URL(fileURLWithPath: "/tmp"), steamExeWindowsPath: "", installDir: URL(fileURLWithPath: "/tmp"), sizeOnDisk: 0)
            game.platform = platform
            return game
        }
        let ours = game(.windows, builtIn: true), bottle = game(.windows, builtIn: false), mac = game(.mac, builtIn: true)
        check(HUDSwitch.keptInSettings(platform: .windows, builtIn: true) && HUDSwitch.keptInSettings(platform: .mac, builtIn: false),
              "Nightforge's games and Mac versions: Settings' switch, as before")
        check(!HUDSwitch.keptInSettings(platform: .windows, builtIn: false), "a CrossOver bottle's game: its own option, as before")

        UserDefaults.standard.set(false, forKey: Prefs.Keys.performanceHUD)
        HUDSwitch.keep(true, for: ours)
        check(Prefs.performanceHUD, "turned on for one of Nightforge's games: Settings' switch is on")
        check(!GameOptionsStore.load(ours.gameID).metalHUD, "… and the game's options are left alone")
        HUDSwitch.keep(false, for: mac)
        check(!Prefs.performanceHUD, "a Mac version: the same switch")
        HUDSwitch.keep(true, for: bottle)
        check(GameOptionsStore.load(bottle.gameID).metalHUD && !Prefs.performanceHUD, "a bottle's game: its option, not Settings'")
        check(HUDSwitch.kept(platform: .windows, builtIn: false, options: GameOptionsStore.load(bottle.gameID))
              && !HUDSwitch.kept(platform: .windows, builtIn: true, options: GameOptionsStore.load(bottle.gameID)),
              "read back where it was kept")
        HUDSwitch.keep(false, for: bottle)

        check(HUDSwitch.environment(shown: true) == ["MTL_HUD_ENABLED": "1", "DXMT_HUD_TOGGLE": "1"], "with the HUD: Apple's HUD and DXMT listening")
        check(HUDSwitch.environment(shown: false).isEmpty, "without it: nothing of it in the game")
        UserDefaults.standard.set(true, forKey: Prefs.Keys.performanceHUD)
        check(Engine.gameEnvironment["MTL_HUD_ENABLED"] == "1" && Engine.gameEnvironment[HUDSwitch.variable] == "1",
              "Steam's environment with the HUD on")
        check(Engine.steamConfigSignature.contains("-hud2-"), "a Steam started with the old HUD (-hud1) restarts once for the variable")
        UserDefaults.standard.set(false, forKey: Prefs.Keys.performanceHUD)
        check(Engine.gameEnvironment["MTL_HUD_ENABLED"] == nil && Engine.gameEnvironment[HUDSwitch.variable] == nil,
              "with it off: neither")
        check(Engine.steamConfigSignature.contains("-hud0-"), "… and a Steam without the HUD keeps its signature")
    }

    // MARK: - Does the engine's DXMT listen?

    @MainActor static func listens() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("hud-switch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let wine = root.appendingPathComponent("engine/bin/wine")
        let file = HUDSwitch.winemetal(wine: wine)
        check(file.path == root.appendingPathComponent("engine/lib/wine/x86_64-unix/winemetal.so").path,
              "where Engine.installGraphics puts DXMT's Unix half")
        check(!HUDSwitch.dxmtListens(wine: wine), "no winemetal.so: it doesn't listen")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let patched = Data(repeating: 7, count: 4096) + Data(HUDSwitch.defaultName.utf8) + [0] + Data(repeating: 9, count: 100)
        try? patched.write(to: file)
        check(HUDSwitch.dxmtListens(wine: wine), "the notification's name, as C keeps it: it listens")
        try? (Data(repeating: 7, count: 300) + Data((HUDSwitch.defaultName + "-other").utf8) + [0]).write(to: file)
        check(!HUDSwitch.dxmtListens(wine: wine), "another file now (its size changed): read again, a longer name isn't it")
        try? Data("io.github.lordhayne.nightforge.dxmt-hud\0".utf8).write(to: file)
        check(!HUDSwitch.dxmtListens(wine: wine), "the untested patch of 8.11. (another name): not this")
    }

    // MARK: - The ask, against DXMT's own code

    @MainActor static func ask(standIn path: String, patch: String, wrapper: [String]) async {
        check(patch.contains("#define NIGHTFORGE_HUD_NAME \"\(HUDSwitch.defaultName)\""), "the patch listens on Nightforge's name")
        check(patch.contains("#define NIGHTFORGE_HUD_FLAG \"\(HUDSwitch.variable)\""), "… when the game has Nightforge's variable")

        let real = HUDSwitch.name
        check(real == HUDSwitch.defaultName && !HUDSwitch.ask(shown: false), "a test program never asks on the real name")
        // A name of the test's own: nothing here may reach a game that runs.
        HUDSwitch.name = "io.github.lordhayne.nightforge.hud-test-\(getpid())"
        defer { HUDSwitch.name = real }

        func start(_ flag: String) -> (Process, Pipe) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: wrapper.isEmpty ? path : "/usr/bin/arch")
            process.arguments = (wrapper.isEmpty ? [] : Array(wrapper.dropFirst()) + [path]) + [flag, HUDSwitch.name]
            let output = Pipe()
            process.standardOutput = output
            var rest = ""
            output.fileHandleForReading.readabilityHandler = { handle in
                let text = String(decoding: handle.availableData, as: UTF8.self)
                DispatchQueue.main.async {
                    rest += text
                    while let line = rest.firstIndex(of: "\n") {
                        said.append(String(rest[..<line]))
                        rest = String(rest[rest.index(after: line)...])
                    }
                }
            }
            try? process.run()
            return (process, output)
        }
        func stop(_ running: (Process, Pipe)) {
            running.0.terminate()
            running.0.waitUntilExit()
            running.1.fileHandleForReading.readabilityHandler = nil
        }

        // Left from an earlier game: asked before this one listened.
        check(HUDSwitch.ask(shown: false), "the ask goes out")
        let listening = start("1")
        check(await next(within: 5) == "up listening", "the stand-in listens, as DXMT with the variable")
        check(await next(within: 0.4) == nil, "what was asked before it listened isn't taken: it may be an earlier game's")

        check(HUDSwitch.ask(shown: false), "hide")
        check(await next(within: 2) == "change 1 shown 0", "… taken with the next frame")
        check(HUDSwitch.ask(shown: true), "show")
        check(await next(within: 2) == "change 2 shown 1", "… shown again")

        // A post that isn't an ask (state 0): nothing changes.
        var token: Int32 = -1
        if notify_register_check(HUDSwitch.name, &token) == NOTIFY_STATUS_OK {
            notify_set_state(token, 0)
            notify_post(HUDSwitch.name)
            notify_cancel(token)
        }
        check(await next(within: 0.4) == nil, "a state that asks nothing changes nothing")
        check(HUDSwitch.ask(shown: false), "hide once more")
        check(await next(within: 2) == "change 3 shown 0", "… and it follows again")
        stop(listening)
        said.removeAll()

        // A game started without the HUD: no variable, DXMT doesn't listen.
        let deaf = start("0")
        check(await next(within: 5) == "up deaf", "without the variable it doesn't listen")
        HUDSwitch.ask(shown: true)
        check(await next(within: 0.4) == nil, "… and no ask reaches it")
        stop(deaf)
    }

    @MainActor static func main() async {
        TestDefaults.useWorkFolder()
        let arguments = CommandLine.arguments
        guard arguments.count >= 3 else { print("usage"); exit(2) }
        let patch = (try? String(contentsOfFile: arguments[2], encoding: .utf8)) ?? ""
        let wrapper = arguments.count > 3 ? arguments[3].split(separator: " ").map(String.init) : []
        rules()
        card()
        kept()
        listens()
        await ask(standIn: arguments[1], patch: patch, wrapper: wrapper)
        if failures == 0 { print("✓ HUDSwitch: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }
}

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
        let shownDXMT = HUDSwitch.start(shown: true, graphics: .dxmt, handsOff: false)
        for way in [GraphicsLayer.dxmt, .d3dmetal, .dxvk] {
            check(HUDSwitch.start(shown: true, graphics: way, handsOff: false) == HUDSwitch.Start(shown: true, listens: true)
                  && HUDSwitch.start(shown: false, graphics: way, handsOff: false) == HUDSwitch.Start(shown: false, listens: true),
                  "\(way.rawValue) draws with Metal: Nightforge's library listens, with the HUD or without")
            check(!HUDSwitch.start(shown: true, graphics: way, handsOff: true).listens,
                  "\(way.rawValue): a game with an anti-cheat is never asked while it runs")
        }
        check(!HUDSwitch.start(shown: true, graphics: .wined3d, handsOff: false).listens, "WineD3D has no Metal layer of its own")
        check(!HUDSwitch.start(shown: true, graphics: nil, handsOff: false).listens, "no way known: no promise")

        func reach(_ platform: Platform?, builtIn: Bool = true, mac: Bool = false, _ graphics: GraphicsLayer?,
                   handsOff: Bool = false, start: HUDSwitch.Start? = nil) -> HUDSwitch.Reach {
            HUDSwitch.reach(platform: platform, builtIn: builtIn, reachesMac: mac, graphics: graphics, handsOff: handsOff, start: start)
        }
        check(reach(.windows, .dxmt, start: shownDXMT) == .live, "DXMT, started with the HUD: at once")
        check(reach(.windows, .dxmt, start: HUDSwitch.Start(shown: false, listens: true)) == .line, "started without it: Nightforge's own line at once")
        check(reach(.windows, .dxmt, start: HUDSwitch.Start(shown: true, listens: false)) == .nextStart, "nobody listens: next start")
        check(reach(.windows, .dxmt, start: nil) == .nextStart, "nothing noted at the start: next start, never a promise")
        check(reach(.windows, .d3dmetal, start: shownDXMT) == .live && reach(.windows, .dxvk, start: shownDXMT) == .live,
              "D3DMetal and DXVK: at once as well")
        check(reach(.windows, .wined3d) == .none, "WineD3D draws with OpenGL, the HUD shows nothing: no card")
        check(reach(.windows, .dxmt, handsOff: true, start: shownDXMT) == .handsOff, "an anti-cheat: next start, and the card says why")
        check(reach(.windows, .d3dmetal, handsOff: true) == .handsOff, "… on any way")
        check(reach(.windows, builtIn: false, nil) == .nextStart, "a game in a CrossOver bottle: its own option, next start")
        check(reach(.mac, mac: true, nil) == .nextStart, "a Mac version Nightforge starts: Apple's default, read at its start")
        check(reach(.mac, mac: false, nil) == .none, "one its own client starts (Battle.net): no card")
        check(reach(nil, .dxmt) == .none, "no game known: nothing")

        check(HUDSwitch.availability(.live) == .ready, "at once: no sentence under the card")
        if case .nextStart(let what) = HUDSwitch.availability(.line, shown: true) {
            check(what.split(separator: ".").count == 1 && what.count < 60, "the line on: one short sentence about the rest (\(what))")
        } else {
            check(false, "the line on: the card says what comes from the next start")
        }
        check(HUDSwitch.availability(.line, shown: false) == .ready, "the line off again: simply off")
        for reach in [HUDSwitch.Reach.live, .line] {
            let on = reach == .live ? L10n.t("Shows up once you continue playing.") : L10n.t("FPS once you continue, the rest from the next start.")
            check(HUDSwitch.availability(reach, shown: true, paused: true) == .onceItRuns(on),
                  "stopped under the menu, on: seen when it runs on (\(reach))")
            check(HUDSwitch.availability(reach, shown: false, paused: true) == .onceItRuns(L10n.t("Goes away once you continue playing.")),
                  "… and off: gone when it runs on (\(reach))")
        }
        for reach in [HUDSwitch.Reach.nextStart, .handsOff, .none] {
            check(HUDSwitch.availability(reach, paused: true) == HUDSwitch.availability(reach), "stopped or not, the same: \(reach)")
        }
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
        check(!OverlayTiles.visible(in: context).map(\.id).contains("hud"), "no HUD known: no row")
        context.hud = OverlayHUD(shown: true, reach: .live)
        check(OverlayTiles.visible(in: context).map(\.id) == ["clock", "volume", "frames", "hud", "shot"],
              "the HUD's row under the graphics: \(OverlayTiles.visible(in: context).map(\.id))")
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
        await ask(standIn: arguments[1], patch: patch, wrapper: wrapper)
        if failures == 0 { print("✓ HUDSwitch: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }
}

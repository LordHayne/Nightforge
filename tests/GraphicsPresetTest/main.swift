// Checks the graphics presets: what each sets at a start, the order "Most compatible" tries the
// ways in, and that options saved before the presets keep their meaning: tests/GraphicsPresetTest/run.sh
import Foundation

@main
struct GraphicsPresetTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func decode(_ json: String) -> GameOptions? {
        try? JSONDecoder().decode(GameOptions.self, from: Data(json.utf8))
    }

    static func profile(_ json: String) -> GameProfile? {
        try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8))
    }

    static func ids(_ analysis: GameAnalysis, _ preset: GraphicsPreset, profile json: String? = nil, d3dMetal: Bool = false) -> [String] {
        let profile = json.flatMap(profile)
        return LaunchHealth.ladder(LaunchHealth.attempts(for: analysis, profile: profile, d3dMetal: d3dMetal, vulkanLayer: true),
                                   preset: preset, profile: profile).map(\.id)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        // MARK: Options saved before the presets
        let untouched = decode(#"{"metalHUD":true,"extraArgs":"-skipintro","graphics":"automatic","metalFX":"automatic"}"#)
        check(untouched?.preset == .automatic && untouched?.metalHUD == true && untouched?.extraArgs == "-skipintro",
              "old options without expert changes read as Automatic, HUD and launch options kept")
        check(decode(#"{"graphics":"dxvk"}"#)?.preset == .custom, "a layer picked by hand reads as Custom")
        check(decode(#"{"fps":40}"#).map { $0.preset == .custom && $0.frameLimit == 40 } == true, "a frame limit picked by hand reads as Custom")
        check(decode(#"{"metalFX":"off"}"#)?.preset == .custom, "MetalFX switched off by hand reads as Custom")
        check(decode(#"{"frameLimit":60,"upscaling":true}"#).map { $0.preset == .custom && $0.frameLimit == 60 && $0.upscaling == .on } == true,
              "0.1.4's fields still read, as Custom")
        check(decode(#"{"hdr":true,"version":"windows"}"#)?.preset == .automatic, "HDR and the version aren't part of a preset")
        check(decode(#"{"preset":"turbo","graphics":"automatic"}"#)?.preset == .automatic,
              "a preset from a newer Nightforge reads like the old options, not as a lost setting")
        var stored = GameOptions()
        stored.choose(.compatible)
        stored.extraArgs = "-dx11"
        let data = (try? JSONEncoder().encode(stored)) ?? Data()
        check((try? JSONDecoder().decode(GameOptions.self, from: data)) == stored, "a preset survives saving")

        // MARK: Picking a preset
        var picked = GameOptions()
        picked.graphics = .dxvk
        picked.frameLimit = 30
        picked.upscaling = .off
        picked.preset = .custom
        picked.metalHUD = true
        picked.choose(.fastest)
        check(picked.preset == .fastest && picked.graphics == .automatic && picked.frameLimit == nil && picked.upscaling == .automatic,
              "a preset puts the expert options back to automatic")
        check(picked.metalHUD, "… and leaves the rest alone")
        var reset = GameOptions()
        reset.choose(.automatic)
        check(reset == GameOptions(), "Automatic is the default, saved as nothing at all")

        let game = GameID.steam(999_999_901)
        GameOptionsStore.save(GameOptions(), for: game)
        GameOptionsStore.choose(.compatible, for: game)
        check(GameOptionsStore.load(game).preset == .compatible, "a preset picked after a failed start is stored")
        GameOptionsStore.save(GameOptions(), for: game)
        check(UserDefaults.standard.data(forKey: "options.\(game.key)") == nil, "back to Automatic leaves nothing behind")

        // MARK: What a start uses
        func preset(_ preset: GraphicsPreset) -> GameOptions {
            var options = GameOptions()
            options.choose(preset)
            return options
        }
        let balanced = preset(.balanced).resolved(refreshRate: 120, profile: nil)
        check(balanced.frameLimit == 60 && balanced.upscaling == .on && balanced.graphics == .automatic,
              "Balanced on 120 Hz: MetalFX, 60 FPS, the layer automatic")
        check(preset(.balanced).resolved(refreshRate: 60, profile: nil).frameLimit == 60, "Balanced on 60 Hz: 60 FPS")
        check(preset(.balanced).resolved(refreshRate: 144, profile: nil).frameLimit == 72, "Balanced on 144 Hz: 72 FPS")
        let fastest = preset(.fastest).resolved(refreshRate: 120, profile: nil)
        check(fastest.frameLimit == 0 && fastest.upscaling == .on, "Fastest: MetalFX, no limit")
        let compatible = preset(.compatible).resolved(refreshRate: 120, profile: nil)
        check(compatible.frameLimit == 60 && compatible.upscaling == .off && compatible.graphics == .automatic,
              "Most compatible: no MetalFX, 60 FPS, the layer from its own order")
        check(preset(.automatic).resolved(refreshRate: 120, profile: nil) == GameOptions(), "Automatic stays automatic")
        var custom = GameOptions()
        custom.preset = .custom
        custom.graphics = .dxvk
        custom.frameLimit = 40
        check(custom.resolved(refreshRate: 120, profile: nil) == custom, "Custom is what the expert options say")

        let noMetalFX = profile(#"{"metalFX": false, "frameLimit": 40}"#)
        check(preset(.balanced).resolved(refreshRate: 120, profile: noMetalFX).upscaling == .off,
              "a game whose profile rules MetalFX out goes without, even on Balanced")
        check(preset(.fastest).resolved(refreshRate: 120, profile: noMetalFX).upscaling == .off, "… and on Fastest")
        check(preset(.balanced).resolved(refreshRate: 120, profile: noMetalFX).frameLimit == 40, "a profile's frame limit stands for Balanced")
        check(preset(.compatible).resolved(refreshRate: 120, profile: noMetalFX).frameLimit == 60, "Most compatible keeps its 60 FPS")

        // Balanced, Fastest and Most compatible fix the limit: nothing to learn against them.
        let paced = GameID.steam(999_999_902)
        for fixed in [GraphicsPreset.balanced, .fastest, .compatible] {
            let pacing = FramePacing.automaticLimit(game: paced, options: preset(fixed).resolved(refreshRate: 120, profile: nil),
                                                    profile: nil, refreshRate: 120)
            check(!pacing.learning, "\(fixed.rawValue): FramePacing doesn't learn")
        }
        let automaticPacing = FramePacing.automaticLimit(game: paced, options: preset(.automatic).resolved(refreshRate: 120, profile: nil),
                                                         profile: nil, refreshRate: 120)
        check(automaticPacing.limit == 60, "Automatic: the display's even rate")
        check(automaticPacing.learning, "… which Automatic learns from")

        // What FramePacing learned stands at the next start – until the display or the layer changes.
        // (Kept in this test program's own defaults under a game ID no store has; removed again.)
        let automatic = preset(.automatic).resolved(refreshRate: 120, profile: nil)
        let pacingKey = "framePacing.\(paced.key)"
        func kept() -> FramePacing.State? {
            UserDefaults.standard.data(forKey: pacingKey).flatMap { try? JSONDecoder().decode(FramePacing.State.self, from: $0) }
        }
        do {
            let context = FramePacing.Context(refreshRate: 120, upscaling: automatic.effectiveUpscaling(), graphics: automatic.graphics)
            UserDefaults.standard.set(try? JSONEncoder().encode(FramePacing.State(context: context, limit: 40)), forKey: pacingKey)
            let learned = FramePacing.automaticLimit(game: paced, options: automatic, profile: nil, refreshRate: 120)
            check(learned.limit == 40 && learned.learning, "the limit it learned: \(learned.limit)")
            // The line under "Frame limit" says so (decided 25.12.2026), and only then.
            func below(_ options: GameOptions, _ own: GameProfile? = nil, at rate: Int) -> [Int] {
                FramePacing.heldBelow(game: paced, options: options, profile: own, refreshRate: rate).map { [$0.even, $0.held] } ?? []
            }
            check(below(automatic, at: 120) == [60, 40], "held below the even rate: \(below(automatic, at: 120))")
            check(below(automatic, at: 60).isEmpty, "nothing learned on another display: nothing to say")
            check(below(automatic, profile(#"{"frameLimit": 30}"#), at: 120).isEmpty, "a profile's limit isn't something this Mac doesn't hold")
            var chosen = automatic
            chosen.frameLimit = 30
            check(below(chosen, at: 120).isEmpty, "nor is the player's own")
            check(FramePacing.automaticLimit(game: paced, options: automatic, profile: nil, refreshRate: 60).limit == 60,
                  "another display starts over")
            // God of War Ragnarök, 24.12.2026: learned on its way's layer, shown as 60 by the row that asked with "Automatic".
            let row = GameOptionsSheet.asStarted(automatic, way: LaunchAttempt(graphics: .d3dmetal))
            let byWay = FramePacing.Context(refreshRate: 60, upscaling: row.effectiveUpscaling(), graphics: .d3dmetal)
            UserDefaults.standard.set(try? JSONEncoder().encode(FramePacing.State(context: byWay, limit: 30)), forKey: pacingKey)
            check(FramePacing.automaticLimit(game: paced, options: row, profile: nil, refreshRate: 60).limit == 30,
                  "the options show the limit the next start takes")
            check(GameOptionsSheet.asStarted(automatic, way: nil).graphics == automatic.graphics, "no list of ways: Automatic, as the start")
            // As the app before 24.12.2026 saved it, without the rule: its half of 60 is forgotten, a step like 40 of 60 stays.
            func old(_ limit: Int, at rate: Int, _ options: GameOptions) -> Int {
                let saved = #"{"context":{"graphics":"d3dmetal","refreshRate":\#(rate),"upscaling":\#(row.effectiveUpscaling())},"#
                    + #""limit":\#(limit),"heldSessions":1,"waitBeforeTrying":3,"trying":false,"ranWith":\#(limit)}"#
                UserDefaults.standard.set(Data(saved.utf8), forKey: pacingKey)
                return FramePacing.automaticLimit(game: paced, options: options, profile: nil, refreshRate: rate).limit
            }
            check(old(30, at: 60, row) == 60, "a half the old rule learned is forgotten: \(old(30, at: 60, row))")
            check(old(40, at: 120, row) == 40, "a smaller step stays: \(old(40, at: 120, row))")
            UserDefaults.standard.set(try? JSONEncoder().encode(FramePacing.State(context: context, limit: 40)), forKey: pacingKey)
            check(FramePacing.automaticLimit(game: paced, options: automatic, profile: profile(#"{"frameLimit": 30}"#), refreshRate: 120) == (30, false),
                  "a profile's limit stands and isn't learned against")

            FramePacing.recordStart(game: paced, options: automatic, profile: nil, refreshRate: 120, logMark: 7, limit: 40, learning: true)
            check(kept()?.limit == 40 && kept()?.mark == 7 && kept()?.ranWith == 40, "a start is noted with its limit, the learned one kept")
            FramePacing.recordStart(game: paced, options: automatic, profile: nil, refreshRate: 120, logMark: 9, limit: 50, learning: false)
            check(kept()?.mark == 9 && kept()?.ranWith == nil, "a limit the player chose says nothing about the game")
            FramePacing.recordStart(game: paced, options: automatic, profile: nil, refreshRate: 60, logMark: 11, limit: 60, learning: true)
            check(kept()?.limit == nil && kept()?.context.refreshRate == 60, "a start on another display starts over")
            check(FramePacing.automaticLimit(game: paced, options: automatic, profile: nil, refreshRate: 120).limit == 60,
                  "back on the first display: the even rate again")
            UserDefaults.standard.removeObject(forKey: pacingKey)
        }

        // Each energy mode keeps its own limit (FramePacing.key): normal play under the game's key as before, Low Power Mode and
        // High Power beside it. A start in one never wipes what another learned, and a session is learned from where its start
        // put it, whatever the mode at the next start.
        do {
            let before = Hardware.current
            func mode(low: Bool = false, high: Bool = false) {
                var state = before
                state.lowPower = low
                state.highPower = high
                Hardware.set(state)
            }
            let highKey = pacingKey + ".highPower", lowKey = pacingKey + ".lowPower"
            func stored(_ key: String) -> FramePacing.State? {
                UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(FramePacing.State.self, from: $0) }
            }
            func put(_ key: String, _ state: FramePacing.State) { UserDefaults.standard.set(try? JSONEncoder().encode(state), forKey: key) }
            func limit() -> Int { FramePacing.automaticLimit(game: paced, options: automatic, profile: nil, refreshRate: 120).limit }
            func start(_ mark: UInt64) {
                FramePacing.recordStart(game: paced, options: automatic, profile: nil, refreshRate: 120, logMark: mark, limit: limit(), learning: true)
                // The Mac may be warm while the tests run: the start's look at the heat isn't what this checks.
                for key in [pacingKey, highKey, lowKey] where stored(key)?.ranHot == true {
                    var cool = stored(key)!
                    cool.ranHot = nil
                    put(key, cool)
                }
            }
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pacing-\(UUID().uuidString)")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: folder.appendingPathComponent("Game.exe").path, contents: Data())
            defer { try? FileManager.default.removeItem(at: folder) }
            func session(_ fps: Double) -> (UInt64) -> String {
                return { _ in String(repeating: "info:  [nightforge-dxmt] Game: \(fps) FPS over 60 s, frames 20 ms on average, slowest 30 ms\n", count: 4) }
            }
            func clean() { for key in [pacingKey, highKey, lowKey] { UserDefaults.standard.removeObject(forKey: key) } }

            clean()
            mode()
            let normal = FramePacing.Context(refreshRate: 120, upscaling: automatic.effectiveUpscaling(), graphics: automatic.graphics)
            check(FramePacing.key(paced, normal) == pacingKey, "normal play: the game's key, as before")
            put(pacingKey, FramePacing.State(context: normal, limit: 40, heldSessions: 2))
            check(limit() == 40, "a state under the old key still counts for normal play")
            // Normal → High Power → normal.
            mode(high: true)
            check(limit() == 60, "High Power: nothing learned there yet, the even rate")
            start(21)
            check(stored(pacingKey)?.limit == 40 && stored(pacingKey)?.heldSessions == 2 && stored(pacingKey)?.mark == nil,
                  "a High Power start leaves normal play's limit and counter")
            check(stored(highKey)?.mark == 21 && stored(highKey)?.ranWith == 60 && stored(highKey)?.context.highPower == true,
                  "…and is noted in its own place")
            mode()
            check(limit() == 40, "back to normal: its 40 again")
            // The next start is in normal mode: its learn reads the High Power session where that start put it.
            FramePacing.learn(game: paced, installDir: folder, log: session(33))
            check(stored(highKey)?.limit == 30 && stored(highKey)?.mark == nil, "High Power learns its own: 30 from a session at 33")
            check(stored(pacingKey)?.limit == 40 && stored(pacingKey)?.heldSessions == 2, "…normal play's 40 untouched")
            mode(high: true)
            check(limit() == 30, "High Power again: its 30")
            mode()
            check(limit() == 40, "normal again: its 40")
            start(31)
            check(stored(pacingKey)?.limit == 40 && stored(pacingKey)?.mark == 31 && stored(highKey)?.limit == 30,
                  "a normal start keeps its 40 and leaves High Power's 30")
            // Two starts in one Play, the mode changed between them: the first's session is over, only the second's is read.
            mode(high: true)
            start(41)
            check(stored(pacingKey)?.mark == nil && stored(highKey)?.mark == 41, "a start in another mode ends the session not read yet")
            mode()
            FramePacing.learn(game: paced, installDir: folder, log: session(60))
            check(stored(highKey)?.mark == nil && stored(highKey)?.limit == 30 && stored(highKey)?.heldSessions == 1
                  && stored(pacingKey)?.limit == 40 && stored(pacingKey)?.heldSessions == 2, "…learned in High Power's place alone")

            // Low Power Mode the same.
            mode(low: true)
            check(limit() == 40, "Low Power Mode: its own even rate, 40 on 120 Hz")
            start(51)
            check(stored(lowKey)?.mark == 51 && stored(lowKey)?.context.lowPower == true && stored(pacingKey)?.limit == 40
                  && stored(highKey)?.limit == 30, "a Low Power start goes to its own place, the others keep theirs")
            mode()
            FramePacing.learn(game: paced, installDir: folder, log: session(33))
            check(stored(lowKey)?.limit == 30 && stored(lowKey)?.mark == nil && stored(pacingKey)?.limit == 40 && stored(highKey)?.limit == 30,
                  "learned in Low Power's place after switching back")
            check(limit() == 40, "normal play: still its 40")
            mode(low: true)
            check(limit() == 30, "Low Power Mode again: its 30")

            // Saved in Low Power Mode before the places: under the game's key. It counts for Low Power Mode, not for normal play,
            // and the next start or learn moves it to its place, unread session and all.
            clean()
            var lowContext = normal
            lowContext.lowPower = true
            put(pacingKey, FramePacing.State(context: lowContext, limit: 30, mark: 61, ranWith: 30))
            mode(low: true)
            check(limit() == 30, "an old Low Power state under the game's key: Low Power Mode's")
            mode()
            check(limit() == 60, "…not normal play's")
            FramePacing.learn(game: paced, installDir: folder, log: session(30))
            check(stored(pacingKey) == nil && stored(lowKey)?.limit == 30 && stored(lowKey)?.heldSessions == 1 && stored(lowKey)?.mark == nil,
                  "…moved to its place, its session learned there")
            clean()
            Hardware.set(before)
        }

        // A hot session teaches FramePacing nothing; High Power mode has its own limit.
        do {
            let ctx = FramePacing.Context(refreshRate: 120, upscaling: true, graphics: nil)
            let slow = [30.0, 30, 31, 30]  // would move a limit of 60 down
            var held = FramePacing.State(context: ctx, limit: 40, heldSessions: 2, mark: 5, ranWith: 40)
            let normal = FramePacing.next(held, rates: slow, standard: 60)
            check(normal.limit != 40 || normal.heldSessions != 2, "a normal session still learns")
            let calm = FramePacing.next(FramePacing.State(context: ctx, limit: 40, heldSessions: 1, mark: 5, ranWith: 40), rates: [40, 40, 40, 40], standard: 60)
            check(calm.heldSessions == 2, "a session that held counts")
            held.ranHot = true
            let hot = FramePacing.next(held, rates: slow, standard: 60)
            check(hot.limit == 40 && hot.heldSessions == 2 && hot.trying == false && hot.waitBeforeTrying == 3, "a hot session changes neither limit nor counter")
            check(FramePacing.next(held, rates: [40, 40, 40, 40], standard: 60).heldSessions == 2, "a hot session that held doesn't count either")
            check(FramePacing.isHot(.serious) && FramePacing.isHot(.critical) && !FramePacing.isHot(.fair) && !FramePacing.isHot(.nominal),
                  "serious and critical are hot, fair isn't")

            // States saved before the new fields still decode; a missing field reads as not hot.
            let old = #"{"context":{"refreshRate":120,"upscaling":true,"lowPower":true},"limit":40,"heldSessions":1,"waitBeforeTrying":3,"trying":false,"mark":7,"ranWith":40}"#
            let decoded = try? JSONDecoder().decode(FramePacing.State.self, from: Data(old.utf8))
            check(decoded?.ranHot == nil && decoded?.limit == 40 && decoded?.context.highPower == nil, "an old saved state decodes")
            let plain = FramePacing.Context(refreshRate: 120, upscaling: true, graphics: nil, lowPower: true)
            check(decoded?.context == plain, "an old context matches a start without High Power")
            var high = plain
            high.highPower = true
            check(high != plain && decoded?.context != high, "a High Power context doesn't match one without")
            let roundTrip = (try? JSONEncoder().encode(plain)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
            check(!roundTrip.contains("highPower"), "no High Power: the field isn't written")
        }

        // MARK: The order "Most compatible" tries the ways in
        let d3d11 = GameAnalysis(apis: [.d3d11])
        check(ids(d3d11, .automatic) == ["dxmt", "dxvk"], "Automatic: DXMT first")
        check(ids(d3d11, .balanced) == ids(d3d11, .automatic) && ids(d3d11, .fastest) == ids(d3d11, .automatic),
              "Balanced and Fastest keep Automatic's order (and what it learned)")
        check(ids(d3d11, .compatible) == ["dxvk", "dxmt"], "Most compatible: DXVK, the way that works with more games, first")
        check(ids(GameAnalysis(apis: [.d3d9]), .compatible) == ["wined3d", "dxvk"], "DirectX 9: Wine's own Direct3D first")
        check(ids(GameAnalysis(apis: [.vulkan]), .compatible) == ids(GameAnalysis(apis: [.vulkan]), .automatic),
              "Vulkan has one way: nothing to reorder")
        check(ids(GameAnalysis(apis: [.d3d12]), .compatible, d3dMetal: true) == ["d3dmetal"], "DirectX 12 only: D3DMetal, the one way it runs")
        // Palworld: tested with DXMT, DXVK shows a black world.
        let unreal = GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal)
        check(ids(unreal, .compatible, profile: #"{"graphics": "dxmt", "source": "mac"}"#).first == "dxmt -dx11",
              "a layer a profile was tested with stays first: \(ids(unreal, .compatible, profile: #"{"graphics": "dxmt", "source": "mac"}"#))")
        // The Last Caretaker: DirectX 11 fails on every layer, DirectX 12 through D3DMetal runs.
        let caretaker = ids(unreal, .compatible, profile: #"{"graphics": "d3dmetal", "source": "mac"}"#, d3dMetal: true)
        check(caretaker == ["d3dmetal", "dxvk -dx11", "dxmt -dx11"], "D3DMetal tested: first, then the safest of the rest: \(caretaker)")
        check(Set(ids(unreal, .compatible)) == Set(ids(unreal, .automatic)), "the same ways, only in another order")

        // MARK: 0.4 menu rebuild: two stellungen, "Balanced" migrated, nothing lost
        check(GraphicsPreset.choices == [.automatic, .fastest], "the first level offers two stellungen")
        check(GraphicsPreset.advancedChoices == [.compatible] && !GraphicsPreset.choices.contains(.balanced), "Most compatible is advanced, Balanced gone")
        check(GraphicsPreset.automatic.label == MenuNames.stellungA && GraphicsPreset.fastest.label == MenuNames.stellungB
              && GraphicsPreset.compatible.label == MenuNames.verträglich, "the names come from MenuNames only")
        func balancedOptions() -> GameOptions {
            var o = GameOptions()
            o.choose(.balanced)
            o.metalHUD = true
            o.extraArgs = "-dx11"
            o.hdr = true
            o.program = "bin/game.exe"
            return o
        }
        let sharpRetina = GameOptionsStore.migrated(balancedOptions(), sharpAndSmooth: true, retina: true, refreshRate: 120)
        check(sharpRetina.preset == .automatic && sharpRetina.frameLimit == nil && sharpRetina.upscaling == .automatic,
              "Balanced with Sharp & smooth on and a Retina screen becomes Automatic")
        check(sharpRetina.metalHUD && sharpRetina.extraArgs == "-dx11" && sharpRetina.hdr && sharpRetina.program == "bin/game.exe",
              "… with HUD, launch options, HDR and program kept")
        let noRetina = GameOptionsStore.migrated(balancedOptions(), sharpAndSmooth: true, retina: false, refreshRate: 120)
        check(noRetina.preset == .custom && noRetina.upscaling == .on && noRetina.frameLimit == nil, "no Retina screen: Custom, MetalFX on, limit as Automatic")
        let sharpOff = GameOptionsStore.migrated(balancedOptions(), sharpAndSmooth: false, retina: true, refreshRate: 120)
        check(sharpOff.preset == .custom && sharpOff.upscaling == .on && sharpOff.frameLimit == 60, "Sharp & smooth off: Custom, MetalFX on, the even 60")
        check(GameOptionsStore.migrated(sharpOff, sharpAndSmooth: true, retina: true, refreshRate: 120) == sharpOff, "other options pass through unchanged")
        for (sharp, retina) in [(false, true), (true, false), (true, true)] {
            let ruled = GameOptionsStore.migrated(balancedOptions(), sharpAndSmooth: sharp, retina: retina, refreshRate: 120,
                                                  metalFXAllowed: false)
            check(ruled.upscaling == .automatic, "a profile that rules MetalFX out is heeded (sharp \(sharp), Retina \(retina))")
        }
        for kept in [GraphicsPreset.fastest, .compatible, .automatic] {
            var o = GameOptions()
            o.choose(kept)
            check(GameOptionsStore.migrated(o, sharpAndSmooth: true, retina: true, refreshRate: 120) == o, "\(kept.rawValue) is not touched")
        }
        // The stored side: a scratch defaults suite.
        let scratch = TestDefaults.suite("menutest")
        let one = GameID.steam(999_999_911), two = GameID.steam(999_999_912), three = GameID.steam(999_999_913)
        let balancedData = (try? JSONEncoder().encode(balancedOptions())) ?? Data()
        var fast = GameOptions()
        fast.choose(.fastest)
        let fastData = (try? JSONEncoder().encode(fast)) ?? Data()
        scratch.set(balancedData, forKey: "options.\(one.key)")
        scratch.set(fastData, forKey: "options.\(two.key)")
        scratch.set(Data("not json".utf8), forKey: "options.\(three.key)")
        let converted = GameOptionsStore.migrateBalanced(defaults: scratch, sharpAndSmooth: true, retina: true, refreshRate: 120)
        func load(_ id: GameID) -> GameOptions? {
            scratch.data(forKey: "options.\(id.key)").flatMap { try? JSONDecoder().decode(GameOptions.self, from: $0) }
        }
        check(converted == 1 && load(one)?.preset == .automatic, "the stored Balanced game became Automatic (\(converted))")
        check(load(two)?.preset == .fastest, "a Fastest game stays")
        check(scratch.data(forKey: "options.\(three.key)") == Data("not json".utf8), "unreadable data is left alone, not deleted")
        check(scratch.data(forKey: GameOptionsStore.backupPrefix + one.key) == balancedData, "the old value is kept as a backup")
        check(scratch.integer(forKey: GameOptionsStore.migrationNoticeKey) == 1, "one hint is due")
        scratch.set(balancedData, forKey: "options.\(two.key)")
        check(GameOptionsStore.migrateBalanced(defaults: scratch, sharpAndSmooth: true, retina: true, refreshRate: 120) == 0
              && load(two)?.preset == .balanced, "it runs once")
        check(GameOptionsStore.takeMigrationNotice(defaults: scratch) != nil, "the hint is shown")
        check(GameOptionsStore.takeMigrationNotice(defaults: scratch) == nil, "… once")
        scratch.removeObject(forKey: GameOptionsStore.migrationKey)
        scratch.set(balancedData, forKey: "options.\(one.key)")
        GameOptionsStore.migrateBalanced(defaults: scratch, sharpAndSmooth: false, retina: true, refreshRate: 120,
                                         facts: { ([one.key], [:]) })
        check(load(one)?.upscaling == .automatic && load(one)?.preset == .custom, "the stored migration heeds it too")

        // Package 6: an Epic game (profile by namespace, resolved to its key) keeps its profile's say.
        let epicKey = GameID.epic("TestAppName").key
        scratch.removeObject(forKey: GameOptionsStore.migrationKey)
        scratch.set(balancedData, forKey: "options.\(epicKey)")
        GameOptionsStore.migrateBalanced(defaults: scratch, sharpAndSmooth: false, retina: true, refreshRate: 120,
                                         facts: { ([epicKey], [epicKey: 40]) })
        let epicLoaded = scratch.data(forKey: "options.\(epicKey)").flatMap { try? JSONDecoder().decode(GameOptions.self, from: $0) }
        check(epicLoaded?.preset == GraphicsPreset.custom && epicLoaded?.upscaling == Choice.automatic && epicLoaded?.frameLimit == 40,
              "Epic game, profile without MetalFX, Sharp & smooth off: no MetalFX, the profile's limit kept")
        let limited = GameOptionsStore.migrated(balancedOptions(), sharpAndSmooth: false, retina: true, refreshRate: 120, profileLimit: 45)
        check(limited.frameLimit == 45 && limited.upscaling == .on, "the profile's limit beats the even one; MetalFX on without a ruling")

        // MARK: 0.4: the switch "Optimise the picture automatically" is gone; who had it off keeps that in each game
        let off = GameOptionsStore.withSwitchOff(GameOptions())
        check(off.preset == .custom && off.upscaling == .off && off.frameLimit == 0, "Automatic with the switch off: no MetalFX, no limit")
        check(!off.effectiveUpscaling() && off.effectiveFrameLimit(displayRefreshRate: 120, profile: profile(#"{"frameLimit": 30}"#)) == 0,
              "… whatever the screen and the profile, as the switch did")
        var own = GameOptions()
        own.preset = .custom
        own.graphics = .dxvk
        own.frameLimit = 45
        let ownOff = GameOptionsStore.withSwitchOff(own)
        check(ownOff.graphics == .dxvk && ownOff.frameLimit == 45 && ownOff.upscaling == .off, "Custom: only what was left to Automatic")
        check(GameOptionsStore.withSwitchOff(fast) == fast, "Fastest never went by the switch")

        let retired = TestDefaults.suite("switchtest")
        let bare = GameID.steam(999_999_921), quickest = GameID.steam(999_999_922), away = GameID.steam(999_999_923), broken = GameID.steam(999_999_924)
        func loadRetired(_ id: GameID) -> GameOptions? {
            retired.data(forKey: "options.\(id.key)").flatMap { try? JSONDecoder().decode(GameOptions.self, from: $0) }
        }
        check(GameOptionsStore.retireSwitch(defaults: retired, installed: { [bare] }) == 0 && loadRetired(bare) == nil, "never touched: nothing changes")
        retired.set(true, forKey: GameOptionsStore.switchKey)
        check(GameOptionsStore.retireSwitch(defaults: retired, installed: { [bare] }) == 0 && loadRetired(bare) == nil
              && retired.object(forKey: GameOptionsStore.switchKey) == nil, "on: only the old value goes")
        retired.set(false, forKey: GameOptionsStore.switchKey)
        retired.set(fastData, forKey: "options.\(quickest.key)")
        retired.set((try? JSONEncoder().encode(own)) ?? Data(), forKey: "options.\(away.key)")
        retired.set(Data("not json".utf8), forKey: "options.\(broken.key)")
        check(GameOptionsStore.retireSwitch(defaults: retired, installed: { [] }) == 0
              && retired.object(forKey: GameOptionsStore.switchKey) as? Bool == false, "no game found yet: it waits for the next scan")
        check(GameOptionsStore.retireSwitch(defaults: retired, installed: { [bare, quickest, broken] }) == 2, "two games change")
        check(loadRetired(bare) == off, "an installed game without options of its own")
        check(loadRetired(away) == ownOff, "a game with options that isn't installed now")
        check(retired.data(forKey: GameOptionsStore.backupPrefix + away.key) != nil, "… its old options kept")
        check(loadRetired(quickest)?.preset == .fastest, "Fastest stays")
        check(retired.data(forKey: "options.\(broken.key)") == Data("not json".utf8), "unreadable options are left alone")
        check(retired.object(forKey: GameOptionsStore.switchKey) == nil && GameOptionsStore.takeMigrationNotice(defaults: retired) != nil,
              "the switch is gone, one hint is due")
        // A Mac that comes from 0.3.x straight to 0.4: "Balanced" first, by the old value of the switch.
        retired.set(false, forKey: GameOptionsStore.switchKey)
        retired.set(balancedData, forKey: "options.\(bare.key)")
        GameOptionsStore.migrateBalanced(defaults: retired, retina: true, refreshRate: 120)
        GameOptionsStore.retireSwitch(defaults: retired, installed: { [bare] })
        check(loadRetired(bare)?.upscaling == .on && loadRetired(bare)?.frameLimit == 60, "Balanced with the switch off: MetalFX and the even 60 stay")

        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }
}

// The look at the graphics ways without a game (docs/ENTWURF-SELBSTTEST.md): what the program's lines mean, when it runs again,
// that a Play ends it without a word, and what a way that failed changes – the order for a game that has never started here,
// nothing for a game that has, a profile, an anti-cheat or the player's own preset.
import Foundation

@main
struct WayCheckTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Verdict = WayCheck.Verdict
    typealias Record = WayCheck.Record

    /// A Play between the look for a quiet moment and the check's first program: the check must not run beside the game's start.
    @MainActor static func playJustBefore() async {
        let fm = FileManager.default, root = fm.temporaryDirectory.appendingPathComponent("way-check-\(getpid())", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        // A Wine that only notes that it was started.
        let wine = root.appendingPathComponent("Libraries/Wine/bin/wine"), started = root.appendingPathComponent("started")
        let program = root.appendingPathComponent("way-check.exe")
        do {
            try fm.createDirectory(at: wine.deletingLastPathComponent(), withIntermediateDirectories: true)
            try "#!/bin/sh\necho x >> '\(started.path)'\nprintf 'ok start\\nok picture\\nok shaders\\nok locks\\ndone\\n'\n".write(to: wine, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: wine.path)
            try PropertyListSerialization.data(fromPropertyList: ["gptkCapable": true], format: .xml, options: 0)
                .write(to: root.appendingPathComponent("Libraries/WhiskyWineVersion.plist"))
            try Data("MZ".utf8).write(to: program)
        } catch { return check(false, "the stand-in Wine is laid out: \(error)") }
        WayCheck.program = program
        WayCheck.record = nil

        var answers: [Bool] = [], asked = 0
        WayCheck.whenQuiet(every: .milliseconds(5), busy: { false }, engine: { wine }, quiet: {
            // Play, while the process list is read – the first time.
            if await MainActor.run(body: { asked += 1; return asked == 1 }) { WayCheck.stop() }
            return true
        }, check: { wine, since in
            let done = await WayCheck.run(wine: wine, since: since)
            await MainActor.run { answers.append(done) }
            return done
        })
        let end = Date().addingTimeInterval(20)
        while answers.isEmpty, Date() < end { try? await Task.sleep(for: .milliseconds(1)) }
        let first = answers.first
        while answers.count < 2, Date() < end { try? await Task.sleep(for: .milliseconds(5)) }
        let starts = ((try? String(contentsOf: started, encoding: .utf8)) ?? "").split(separator: "\n").count
        check(first == false, "a Play while the quiet moment was looked for calls the check off")
        check(answers == [false, true] && starts == 1 && WayCheck.record?.fine == ["dxmt"] && WayCheck.record?.tries == 1,
              "…nothing was started then, no try used up, and it has its turn at the next quiet moment (\(answers), \(starts) started)")
        WayCheck.record = nil
        WayCheck.program = nil
    }

    static func main() async {
        TestDefaults.useWorkFolder()

        // MARK: The program's lines
        let fine = "ok start\r\nok picture\r\nok shaders\r\nok locks\r\ndone\r\n"
        check(Verdict(output: fine) == .fine, "every step ok, with Windows' line ends")
        check(Verdict(output: "[mvk-info] no matter\n" + fine) == .fine, "what others print between is passed over")
        check(Verdict(output: "ok start\r\nok picture\r\nno shaders geometry wrong 0x00000000\r\nok locks\r\ndone\r\n") == .failed("shaders geometry wrong 0x00000000"),
              "one part of it wrong, by its name")
        check(Verdict(output: "ok start\r\nok picture\r\nno locks crash 0xc000001d\n") == .failed("locks crash 0xc000001d"), "REANIMAL's fault, by its step")
        check(Verdict(output: "ok start\r\nno picture hang 0x00000000\n") == .failed("picture hang 0x00000000"), "a hang is a failure")
        check(Verdict(output: "ok start\r\nno picture wrong 0x00000000\r\nok locks\r\ndone\r\n") == .failed("picture wrong 0x00000000"),
              "a wrong picture, though the rest went on")
        for (text, why) in [("", "no word at all"), ("ok start\r\nok picture\r\n", "stopped halfway"), ("can't d3dcompiler_47.dll\r\n", "no compiler"),
                            ("done\r\n", "done without its steps"), ("ok start\r\nok picture\r\nok locks\r\ndone\r\n", "a step left out"), ("ok start\r\nok picture\r\nok shaders\r\ndone\r\n", "another left out")] {
            check(Verdict(output: text) == .unknown, "tells nothing: \(why)")
        }
        check(Verdict.isLast(fine) && Verdict.isLast("ok start\r\nno locks crash 0xc0000005\n") && Verdict.isLast("no start hang 0x00000000\n")
              && Verdict.isLast("can't compile\r\n"), "its last word")
        check(!Verdict.isLast("ok start\r\nno picture wrong 0x00000000\r\n") && !Verdict.isLast(""), "more is to come")

        // MARK: When it runs
        let both: [GraphicsLayer] = [.dxmt, .d3dmetal]
        let good = Record(stamp: "a", at: Date(), fine: ["dxmt", "d3dmetal"])
        check(WayCheck.due(nil, stamp: "a", layers: both), "never yet")
        check(!WayCheck.due(good, stamp: "a", layers: both), "nothing has changed")
        check(WayCheck.due(good, stamp: "b", layers: both), "something has")
        check(!WayCheck.due(nil, stamp: "a", layers: []), "no way to look at")
        check(!WayCheck.due(Record(stamp: "a", at: Date(), fine: ["dxmt"], failed: ["d3dmetal": "locks crash"]), stamp: "a", layers: both), "a failure is an answer")
        check(WayCheck.due(Record(stamp: "a", at: Date(), fine: ["dxmt"], tries: 2), stamp: "a", layers: both)
              && !WayCheck.due(Record(stamp: "a", at: Date(), fine: ["dxmt"], tries: 3), stamp: "a", layers: both), "no answer: three times, then not until a change")
        let base = WayCheck.stamp(macOS: "26A1", wine: "/w", d3dMetal: "3.0", library: "x", files: ["d3d11.dll 1 1"])
        let others = [WayCheck.stamp(macOS: "26A2", wine: "/w", d3dMetal: "3.0", library: "x", files: ["d3d11.dll 1 1"]),
                      WayCheck.stamp(macOS: "26A1", wine: "/w2", d3dMetal: "3.0", library: "x", files: ["d3d11.dll 1 1"]),
                      WayCheck.stamp(macOS: "26A1", wine: "/w", d3dMetal: "4.0", library: "x", files: ["d3d11.dll 1 1"]),
                      WayCheck.stamp(macOS: "26A1", wine: "/w", d3dMetal: "3.0", library: "y", files: ["d3d11.dll 1 1"]),
                      WayCheck.stamp(macOS: "26A1", wine: "/w", d3dMetal: "3.0", library: "x", files: ["d3d11.dll 1 2"])]
        check(Set(others + [base]).count == 6, "macOS, Wine, D3DMetal, Nightforge's library, a way's DLL: each a change")
        check(base == WayCheck.stamp(macOS: "26A1", wine: "/w", d3dMetal: "3.0", library: "x", files: ["d3d11.dll 1 1"]), "…and the same otherwise")
        check(!WayCheck.macOSBuild.isEmpty && !WayCheck.macOSBuild.contains("\0"), "macOS's build is known")

        // MARK: A run
        var asked: [GraphicsLayer] = []
        func looked(_ answers: [GraphicsLayer: [Verdict]], before: Record? = nil, stopAfter: Int = 99) async -> Record? {
            asked = []
            return await WayCheck.looked(at: both, stamp: "a", before: before, now: Date(), still: { asked.count < stopAfter }) { layer in
                asked.append(layer)
                return answers[layer]?[asked.filter { $0 == layer }.count - 1] ?? .unknown
            }
        }
        var run = await looked([.dxmt: [.fine], .d3dmetal: [.fine]])
        check(run?.fine == ["dxmt", "d3dmetal"] && run?.failed == [:] && asked == both, "both fine: one look each")
        run = await looked([.dxmt: [.fine], .d3dmetal: [.failed("locks crash"), .failed("locks hang")]])
        check(run?.failed == ["d3dmetal": "locks crash"] && asked == [.dxmt, .d3dmetal, .d3dmetal], "failed twice: failed")
        run = await looked([.dxmt: [.fine], .d3dmetal: [.failed("start"), .fine]])
        check(run?.fine == ["dxmt", "d3dmetal"] && run?.failed == [:], "failed once, then fine: fine")
        run = await looked([.dxmt: [.failed("start"), .unknown], .d3dmetal: [.fine]])
        check(run?.fine == ["d3dmetal"] && run?.failed == [:] && run?.complete(both) == false, "failed, then no answer: not known")
        run = await looked([.dxmt: [.failed("start"), .failed("start")], .d3dmetal: [.fine]], stopAfter: 1)
        check(run == nil && asked == [.dxmt], "a Play in the first look: no record, nothing more is started")
        run = await looked([.dxmt: [.fine], .d3dmetal: [.fine]], stopAfter: 2)
        check(run == nil, "…in the last one too")
        run = await looked([:], before: Record(stamp: "a", at: Date(), tries: 1))
        check(run?.tries == 2, "another try on the same stamp")
        run = await looked([:], before: Record(stamp: "z", at: Date(), tries: 3))
        check(run?.tries == 1, "…counted anew after a change")

        await playJustBefore()

        // MARK: What it says for a start
        let bad = Record(stamp: "a", at: Date(), fine: ["dxmt"], failed: ["d3dmetal": "locks crash 0xc000001d"])
        check(WayCheck.avoided(bad, stamp: "a") == [.d3dmetal], "the way that failed")
        check(WayCheck.avoided(bad, stamp: "b").isEmpty, "not after a change: not known any more")
        check(WayCheck.avoided(Record(stamp: "a", at: Date(), failed: ["dxmt": "start", "d3dmetal": "start"]), stamp: "a").isEmpty, "every way failed: the fault lies elsewhere")
        check(WayCheck.avoided(nil, stamp: "a").isEmpty && WayCheck.avoided(good, stamp: "a").isEmpty, "nothing to avoid")
        WayCheck.record = bad
        check(WayCheck.record == bad, "the record is kept")
        WayCheck.record = nil
        check(WayCheck.record == nil && WayCheck.avoidedNow().isEmpty, "…and goes")
        check(WayCheck.line(bad, layers: both, seconds: 5.24) == "Way check without a game: dxmt fine, d3dmetal failed twice (locks crash 0xc000001d), 5.2 s", "the log's line")
        check(WayCheck.line(Record(stamp: "a", at: Date()), layers: [.dxmt], seconds: 1) == "Way check without a game: dxmt no answer, 1.0 s", "…without an answer")

        // MARK: Its environment
        let home = URL(fileURLWithPath: "/tmp/check/home")
        let plain = ["HOME": "/Users/x", "WINEDLLOVERRIDES": "mscoree,mshtml=", "WINEPREFIX": "/p"]
        let metal = WayCheck.environment(for: .d3dmetal, base: plain, overrides: ["d3d12": "builtin", "dxgi": "builtin"], home: home)
        check(metal["WINEDLLOVERRIDES"] == "mscoree,mshtml=;d3d12=b;dxgi=b" && metal["WINEPREFIX"] == "/p", "D3DMetal: Wine's own DLLs")
        check(metal["HOME"] == home.path && metal[D3DMetalPace.marker] == "1", "…with the fix a game gets, its permit not the game's")
        let dxmt = WayCheck.environment(for: .dxmt, base: plain, overrides: Engine.layerOverrides(.dxmt, d3dMetalEngine: true), home: home)
        check(dxmt["WINEDLLOVERRIDES"] == "mscoree,mshtml=;d3d10core=n;d3d11=n;d3d12=n;d3d12core=n;dxgi=n" && dxmt["HOME"] == "/Users/x"
              && dxmt[D3DMetalPace.marker] == nil, "DXMT: the prefix's DLLs, nothing of D3DMetal's")
        check(dxmt["DXVK_STATE_CACHE"] == nil && WayCheck.environment(for: .dxvk, base: plain, overrides: [:], home: home)["DXVK_STATE_CACHE"] == "0", "DXVK leaves no cache behind")
        let exe = URL(fileURLWithPath: "/tmp/check/way-check.exe")
        check(WayCheck.arguments(for: .d3dmetal, program: exe).dropFirst() == ["dx12", "1"] && WayCheck.arguments(for: .dxmt, program: exe).dropFirst() == ["dx11", "1"]
              && WayCheck.arguments(for: .dxvk, program: exe).dropFirst() == ["dx11", "1", "-geometry"], "each way by its interface, without what it is known to lack")

        // MARK: The order of a game's ways
        let unreal = GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal, engineVersion: "4.27")
        let game = GameID.steam(992_101)
        func ways(avoid: Set<GraphicsLayer>, profile json: String? = nil, reports: [SourceHint] = [], preset: GraphicsPreset = .automatic, rules: WayRules? = WayRules.builtIn,
                  analysis: GameAnalysis? = nil) -> LaunchHealth.StartWays {
            LaunchHealth.startWays(for: analysis ?? unreal, profile: json.flatMap { try? JSONDecoder().decode(GameProfile.self, from: Data($0.utf8)) }, hint: reports.first,
                                   reports: reports, game: game, preset: preset, sort: [:], rules: rules, avoid: avoid, d3dMetal: true, vulkanLayer: false, kosmicKrisp: false)
        }
        func ids(_ ways: LaunchHealth.StartWays) -> [String] { ways.attempts.map(\.id) }
        LaunchHealth.reset(game)
        let usual = ways(avoid: [])
        check(ids(usual).first == "d3dmetal" && usual.rule == "R1" && usual.avoided.isEmpty && ids(usual).count > 1, "nothing to avoid: as ever")
        let moved = ways(avoid: [.d3dmetal])
        check(ids(moved) == Array(ids(usual).dropFirst()) + ["d3dmetal"] && moved.avoided == [.d3dmetal] && moved.rule == nil,
              "a game that has never started here: D3DMetal goes last, though a rule names it")
        check(ways(avoid: [.dxvk, .dxmt, .d3dmetal]).attempts == usual.attempts && ways(avoid: [.dxvk, .dxmt, .d3dmetal]).avoided.isEmpty, "every way: as ever")
        check(ways(avoid: [.wined3d]).attempts == usual.attempts && ways(avoid: [.wined3d]).avoided.isEmpty, "a way it doesn't have")
        for source in ["mac", "umu"] {
            check(ids(ways(avoid: [.d3dmetal], profile: #"{"graphics": "d3dmetal", "source": "\#(source)"}"#)).first == "d3dmetal", "a profile's way stands (\(source))")
        }
        check(ways(avoid: [.d3dmetal], preset: .compatible).avoided.isEmpty, "the player's Most compatible has its own order")
        let guarded = ways(avoid: [], rules: nil)
        check(guarded.attempts.count > 1 && ways(avoid: [guarded.attempts[0].graphics], rules: nil).attempts == guarded.attempts, "an anti-cheat: its way never changes by itself")

        // It keeps the order it started on, whatever the check says next.
        LaunchHealth.recordStart(game, moved.attempts)
        check(ways(avoid: []).attempts == moved.attempts && ways(avoid: [.d3dmetal]).attempts == moved.attempts, "started on it: the order stays")
        LaunchHealth.confirm(game, moved.attempts)
        check(LaunchHealth.current(game, ways(avoid: []).attempts) == (0, true), "…with its confirmed way")
        LaunchHealth.reset(game)
        LaunchHealth.recordStart(game, usual.attempts)
        LaunchHealth.confirm(game, usual.attempts)
        check(ways(avoid: [.d3dmetal]).attempts == usual.attempts, "a way proven here stands over the check")
        LaunchHealth.reset(game)
        LaunchHealth.recordStart(game, [LaunchAttempt(graphics: .wined3d), LaunchAttempt(graphics: .dxmt)])
        check(ways(avoid: [.d3dmetal]).attempts == ways(avoid: []).attempts, "started here on other ways: the check changes nothing")
        LaunchHealth.reset(game)

        // A report's way stays behind all of its own, so the order is known again.
        let grown = LaunchAttempt(graphics: .wined3d)
        LadderGrowth.keep(grown, for: game)
        let two = ways(avoid: [.d3dmetal])
        check(ids(two).last == "d3dmetal" && ids(two).contains("wined3d"), "behind what the diagnosis added")
        LaunchHealth.recordStart(game, two.attempts)
        check(ways(avoid: []).attempts == two.attempts, "…and kept")
        LaunchHealth.reset(game)
        let dx12 = GameAnalysis(apis: [.d3d12, .vulkan], is64Bit: true), report = SourceHint(graphics: .d3dmetal, source: "highball")
        LadderGrowth.keep(grown, for: game)
        let reported = ways(avoid: [.dxmt], reports: [report], analysis: dx12)
        check(ids(reported) == ["wined3d", "dxmt", "d3dmetal"] && reported.avoided == [.dxmt] && reported.reported.count == 1,
              "a report's way stays at the end: \(ids(reported))")
        LaunchHealth.recordStart(game, reported.attempts)
        check(ways(avoid: [], reports: [report], analysis: dx12).attempts == reported.attempts, "…and the order is known again")
        LaunchHealth.reset(game)
        let single = ways(avoid: [.dxmt], reports: [report], analysis: dx12)
        check(ids(single) == ["dxmt", "d3dmetal"] && single.avoided.isEmpty, "its only own way stays first, a report's never leads")

        print(failures == 0 ? "✓ WayCheckTest" : "✗ WayCheckTest: \(failures)")
        exit(failures == 0 ? 0 : 1)
    }
}

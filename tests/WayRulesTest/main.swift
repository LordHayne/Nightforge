// Way rules as data (docs/ENTWURF-SMARTER-START.md 7, package 3): how a rule is read, when it holds, which copy of the
// rules counts, and the order of what picks a game's first way – a way confirmed here and a profile over the rules, the
// rules over the reports, the reports over what games of the same sort proved – with the games of the measure as cases.
import Foundation

@main
struct WayRulesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func rule(_ json: String) -> WayRule? {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8))).flatMap(WayRule.parse)
    }

    static func profile(_ json: String) -> GameProfile? {
        try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8))
    }

    static func document(_ rules: String, format: String = "1", changed: String = "\"2026-12-13T13:55:28Z\"") -> String {
        #"{"formatVersion": \#(format), "changed": \#(changed), "rules": [\#(rules)]}"#
    }

    static let r1 = #"{"id": "R1", "when": {"engine": "unreal", "engineFrom": "4.26", "apisAll": ["d3d12"]}, "then": {"first": "d3dmetal"}}"#
    static let r2b = #"{"id": "R2b", "when": {"engine": "other", "apisAll": ["d3d11", "d3d12"], "d3d12Program": false, "pcgwDirectXNot": ["12"]}, "then": {"first": "dxmt"}}"#

    static func decide(_ analysis: GameAnalysis, profile: GameProfile? = nil, hint: SourceHint? = nil, rules: WayRules? = WayRules.builtIn,
                       facts: GameFacts = GameFacts(), d3dMetal: Bool = true) -> LaunchHealth.Decided {
        LaunchHealth.decide(for: analysis, profile: profile, hint: hint, rules: rules, facts: facts, d3dMetal: d3dMetal, vulkanLayer: false,
                            kosmicKrisp: false, filesDecide: true)
    }

    static func ids(_ decided: LaunchHealth.Decided) -> [String] { decided.attempts.map(\.id) }

    static func main() async {
        TestDefaults.useWorkFolder()

        // MARK: Reading a rule
        let parsed = rule(r1)
        check(parsed == WayRule(id: "R1", engine: "unreal", engineFrom: WayRule.Version("4.26"), apisAll: [.d3d12], first: .d3dmetal),
              "R1 as the list writes it")
        check(rule(#"{"id": "x", "about": "a note", "measured": {"on": "2026-12-13"}, "when": {"bits": 32}, "then": {"add": ["wined3d"]}}"#)?.add == [.wined3d],
              "notes beside the rule are for people; a rule may only add a way")
        for (json, why) in [
            (#"{"id": "x", "when": {"engine": "unreal", "sourceEngine": 2}, "then": {"first": "dxmt"}}"#, "a condition this version doesn't know"),
            (#"{"id": "x", "when": {"engine": "unreal"}, "then": {"first": "dxmt", "env": {"A": "1"}}}"#, "a way this version can't take"),
            (#"{"id": "x", "when": {"engine": "unreal"}, "then": {"first": "metal4"}}"#, "a layer it doesn't have"),
            (#"{"id": "x", "when": {"engine": "unreal"}, "then": {"first": "automatic"}}"#, "Automatic is no way"),
            (#"{"id": "x", "when": {}, "then": {"first": "dxmt"}}"#, "no condition: it would hold for every game"),
            (#"{"id": "x", "when": {"engine": "unreal"}, "then": {}}"#, "no way"),
            (#"{"id": "x", "when": {"bits": "64"}, "then": {"first": "dxmt"}}"#, "bits as text"),
            (#"{"id": "x", "when": {"bits": true}, "then": {"first": "dxmt"}}"#, "bits as a yes"),
            (#"{"id": "x", "when": {"bits": 16}, "then": {"first": "dxmt"}}"#, "bits other than 32 or 64"),
            (#"{"id": "x", "when": {"d3d12Program": 1}, "then": {"first": "dxmt"}}"#, "a number for a yes"),
            (#"{"id": "x", "when": {"apisAll": ["d3d13"]}, "then": {"first": "dxmt"}}"#, "an interface the analysis doesn't know"),
            (#"{"id": "x", "when": {"apisAll": []}, "then": {"first": "dxmt"}}"#, "an empty list of interfaces"),
            (#"{"id": "x", "when": {"engineFrom": "4.x"}, "then": {"first": "dxmt"}}"#, "a version that isn't one"),
            (#"{"id": "x", "when": {"pcgwDirectXNot": []}, "then": {"first": "dxmt"}}"#, "an empty DirectX list"),
            (#"{"id": "x", "when": {"engine": "unreal"}, "then": {"add": ["dxmt", "vkd3d"]}}"#, "one way to add it doesn't have"),
            (#"{"when": {"engine": "unreal"}, "then": {"first": "dxmt"}}"#, "no id"),
        ] {
            check(rule(json) == nil, "left out whole: \(why)")
        }

        // MARK: Reading a list
        let list = WayRules.decode(Data(document(r1 + ", " + r2b).utf8), origin: .app)
        check(list?.rules.map(\.id) == ["R1", "R2b"] && list?.origin == .app && list?.changed == "2026-12-13T13:55:28Z", "a list as profiles/way-rules.json is")
        check(WayRules.decode(Data(document(r1 + #", {"id": "new", "when": {"gpu": "m6"}, "then": {"first": "dxmt"}}"#).utf8), origin: .app)?.rules.map(\.id) == ["R1"],
              "a rule it can't read costs only itself")
        check(WayRules.decode(Data(document(r1, format: "2").utf8), origin: .app) == nil, "a newer format: the whole list is left for the next copy")
        check(WayRules.decode(Data(document(r1, format: "\"1\"").utf8), origin: .app) == nil
              && WayRules.decode(Data(document(r1, format: "true").utf8), origin: .app) == nil, "…and one that isn't a number")
        check(WayRules.decode(Data(document(r1, changed: "\"13.12.2026\"").utf8), origin: .app) == nil
              && WayRules.decode(Data(#"{"formatVersion": 1, "rules": []}"#.utf8), origin: .app) == nil, "a stamp as date -u writes it, or none")
        check(WayRules.decode(Data("not json".utf8), origin: .app) == nil && WayRules.decode(Data("[]".utf8), origin: .app) == nil, "not a list at all")
        check(WayRules.decode(Data(document("").utf8), origin: .app)?.rules == [], "an empty list is a list without rules")
        let profileList = #"{"formatVersion": 1, "games": {}, "wayRules": \#(document(r1))}"#
        check(WayRules.inProfileList(Data(profileList.utf8))?.origin == .list && WayRules.inProfileList(Data(profileList.utf8))?.rules.count == 1,
              "the signed list brings them as wayRules")
        check(WayRules.inProfileList(Data(#"{"formatVersion": 1, "games": {}}"#.utf8)) == nil, "a list from before them has none")
        if let data = FileManager.default.contents(atPath: "profiles/way-rules.json") {
            check(WayRules.decode(data, origin: .app)?.rules.map(\.id) == WayRules.builtIn.rules.map(\.id), "the app's own copy reads, with the rules built in")
        } else {
            check(false, "profiles/way-rules.json unreadable")
        }

        // MARK: Which copy counts
        func rules(_ changed: String, _ origin: WayRules.Origin, _ ids: [String] = []) -> WayRules {
            WayRules(changed: changed, rules: ids.map { WayRule(id: $0, engine: "unity", first: .dxvk) }, origin: origin)
        }
        let older = rules("2026-12-13T10:00:00Z", .list), newer = rules("2026-12-20T10:00:00Z", .app)
        check(WayRules.pick(list: older, app: newer) == newer, "the app brings newer rules than the list kept: the app's")
        check(WayRules.pick(list: rules("2026-12-24T00:00:00Z", .list), app: newer).origin == .list, "an update of the list newer than the app: the list's")
        check(WayRules.pick(list: rules("2026-12-20T10:00:00Z", .list), app: newer).origin == .list, "the same day: the signed list's")
        check(WayRules.pick(list: nil, app: newer) == newer && WayRules.pick(list: older, app: nil) == older, "one copy: that one")
        check(WayRules.pick(list: nil, app: nil) == WayRules.builtIn, "none readable: the built-in ones")
        check(WayRules.pick(list: rules("2026-12-24T00:00:00Z", .list), app: newer).rules.isEmpty, "a list that wants none has none")

        // MARK: When a rule holds
        let unreal427 = GameAnalysis(apis: [.d3d9, .d3d11, .d3d12, .openGL], engine: .unreal, engineVersion: "4.27", is64Bit: true)
        var deadIsland = unreal427
        deadIsland.engineVersion = "4.25"
        var itTakesTwo = unreal427
        itTakesTwo.engineVersion = "4.26"
        var wukong = unreal427
        wukong.engineVersion = "5.0"
        var unknownVersion = unreal427
        unknownVersion.engineVersion = nil
        let ue = parsed!
        check(ue.holds(for: unreal427, facts: GameFacts()) && ue.holds(for: itTakesTwo, facts: GameFacts()) && ue.holds(for: wukong, facts: GameFacts()),
              "R1: Unreal 4.26, 4.27 and 5 with DirectX 12")
        check(!ue.holds(for: deadIsland, facts: GameFacts()) && !ue.holds(for: unknownVersion, facts: GameFacts()),
              "…not 4.25 (Dead Island 2), not where the version isn't known")
        check(!ue.holds(for: GameAnalysis(apis: [.d3d11], engine: .unreal, engineVersion: "4.27"), facts: GameFacts()), "…nor without DirectX 12")
        let below = WayRule(id: "x", engineBelow: WayRule.Version("4.26"), first: .dxmt)
        check(below.holds(for: deadIsland, facts: GameFacts()) && !below.holds(for: itTakesTwo, facts: GameFacts()) && !below.holds(for: unknownVersion, facts: GameFacts()),
              "below a version: up to the one before it")
        let justCause = GameAnalysis(apis: [.d3d11, .d3d12], is64Bit: true)
        var control = justCause
        control.d3d12Program = "Control_DX12.exe"
        let own = rule(r2b)!
        check(own.holds(for: justCause, facts: GameFacts()) && own.holds(for: justCause, facts: GameFacts(pcgwDirectX: ["11", "12"]))
              && own.holds(for: justCause, facts: GameFacts(pcgwDirectX: ["12", "11"])), "R2b: Just Cause 4, Overwatch – PCGamingWiki silent or naming 11 as well")
        check(!own.holds(for: justCause, facts: GameFacts(pcgwDirectX: ["12"])), "…not where it lists DirectX 12 alone (Guardians of the Galaxy)")
        check(!own.holds(for: control, facts: GameFacts()), "…not with a DirectX 12 program of its own (Control)")
        check(WayRule(id: "x", pcgwDirectX: ["12"], first: .d3dmetal).holds(for: justCause, facts: GameFacts(pcgwDirectX: ["12"]))
              && !WayRule(id: "x", pcgwDirectX: ["12"], first: .d3dmetal).holds(for: justCause, facts: GameFacts()), "a PCGamingWiki list wanted: unknown isn't it")
        let farCry = GameAnalysis(apis: [.d3d9, .d3d10, .d3d11, .openGL], is64Bit: false)
        let r3 = WayRule(id: "R3", apisAll: [.d3d9], apisAny: [.d3d10, .d3d11], bits: 32, add: [.wined3d])
        check(r3.holds(for: farCry, facts: GameFacts()) && !r3.holds(for: GameAnalysis(apis: [.d3d9], is64Bit: false), facts: GameFacts())
              && !r3.holds(for: GameAnalysis(apis: [.d3d9, .d3d11]), facts: GameFacts()), "any of, and bits: a game whose width isn't known has none")
        check(!WayRule(id: "x", apisNone: [.d3d12], first: .dxmt).holds(for: justCause, facts: GameFacts()), "none of")
        var withPhysX = unreal427
        withPhysX.middleware = ["physx3", "steamworks"]
        withPhysX.launcher = "EA app"
        check(WayRule(id: "x", middleware: ["physx3"], launcher: "EA app", first: .dxmt).holds(for: withPhysX, facts: GameFacts())
              && !WayRule(id: "x", middleware: ["physx3", "fmod"], first: .dxmt).holds(for: withPhysX, facts: GameFacts())
              && !WayRule(id: "x", launcher: "Ubisoft Connect", first: .dxmt).holds(for: withPhysX, facts: GameFacts()), "libraries and launcher")
        let both = WayRules(changed: "2026-12-13T13:55:28Z", rules: [ue, WayRule(id: "late", engine: "unreal", first: .dxvk)], origin: .app)
        check(both.match(unreal427, facts: GameFacts(), d3dMetal: true)?.id == "R1", "the first rule that holds wins")
        check(both.match(unreal427, facts: GameFacts(), d3dMetal: false)?.id == "late", "one naming D3DMetal where there is none: the next")

        // MARK: What picks the first way (pure)
        let r1Ladder = ["d3dmetal", "dxmt -dx11", "dxvk -dx11"]
        check(ids(decide(unreal427, rules: nil)).first == "dxmt -dx11", "up to 0.3.8: Unreal held to DirectX 11")
        check(ids(decide(unreal427)) == r1Ladder && decide(unreal427).from == .rule("R1"), "R1: D3DMetal first, without -dx11, the rest behind it")
        check(ids(decide(unreal427, d3dMetal: false)) == ["dxmt -dx11", "dxvk -dx11", "dxmt"] && decide(unreal427, d3dMetal: false).from == .usual,
              "…not where the engine has no D3DMetal")
        check(ids(decide(justCause)) == ["dxmt", "dxvk", "d3dmetal"] && decide(justCause).rule == "R2b", "R2b: DXMT first")
        check(ids(decide(justCause, facts: GameFacts(pcgwDirectX: ["12"]))).first == "d3dmetal"
              && decide(justCause, facts: GameFacts(pcgwDirectX: ["12"])).from == .files, "…Guardians: the files' DirectX 12")
        // A rule over a report.
        let highballDXMT = SourceHint(graphics: .dxmt, source: "highball"), highballMetal = SourceHint(graphics: .d3dmetal, source: "highball")
        check(ids(decide(unreal427, hint: highballDXMT)) == r1Ladder, "a rule goes before a report")
        check(ids(decide(unreal427, hint: highballDXMT, rules: nil)).first == "dxmt -dx11", "…up to 0.3.8 the report went first")
        // R5: a report only where the files show nothing.
        check(ids(decide(deadIsland, hint: highballMetal)).first == "dxmt -dx11" && decide(deadIsland, hint: highballMetal).report == nil,
              "Dead Island 2: the files before Highball's D3DMetal (R5)")
        check(ids(decide(deadIsland, hint: highballMetal, rules: nil)).first == "d3dmetal", "…which went first up to 0.3.8")
        let gtfo = GameAnalysis(apis: [.d3d11], engine: .unity, engineVersion: "2019.4", is64Bit: true)
        check(ids(decide(gtfo, hint: SourceHint(graphics: .d3dmetal))).first == "dxmt", "GTFO: AppleGamingWiki's D3DMetal no longer first")
        check(ids(decide(control, hint: highballDXMT)).first == "d3dmetal", "Control: the files' DirectX 12 program before Highball's DXMT")
        let nothing = GameAnalysis(is64Bit: true)
        check(ids(decide(nothing, hint: SourceHint(graphics: .dxvk, source: "highball"))).first == "dxvk"
              && decide(nothing, hint: SourceHint(graphics: .dxvk, source: "highball")).from == .report
              && decide(nothing, hint: SourceHint(graphics: .dxvk, source: "highball")).report == .dxvk, "files that show nothing: the report goes first")
        check(decide(nothing).from == .usual && ids(decide(nothing)).first == "d3dmetal", "…and without one the usual guess")
        // A profile over a rule; with a profile the rules change nothing.
        for (json, why) in [(#"{"graphics": "dxvk", "source": "mac"}"#, "tested"), (#"{"graphics": "dxvk", "source": "umu"}"#, "untested")] {
            check(ids(decide(unreal427, profile: profile(json))).first == "dxvk -dx11" && decide(unreal427, profile: profile(json)).from == .profile,
                  "a profile goes before a rule (\(why))")
        }
        for analysis in [unreal427, deadIsland, justCause, control, gtfo, farCry, nothing, GameAnalysis(apis: [.d3d9], is64Bit: false)] {
            for json in [#"{"graphics": "d3dmetal", "source": "mac"}"#, #"{"graphics": "dxmt", "source": "mac"}"#, #"{"graphics": "wined3d", "source": "mac"}"#] {
                check(decide(analysis, profile: profile(json), hint: highballMetal) == LaunchHealth.Decided(
                        attempts: decide(analysis, profile: profile(json), hint: highballMetal, rules: nil).attempts, from: .profile, report: nil, byRules: true),
                      "a game with a profile keeps its ways: \(analysis.summary), \(json)")
            }
        }
        // A rule that adds a way.
        let adding = WayRules(changed: "2026-12-13T13:55:28Z", rules: [r3, WayRule(id: "metal", engine: "unity", add: [.d3dmetal])], origin: .app)
        check(decide(farCry, rules: adding).attempts.filter { $0.graphics == .wined3d }.count == 1, "WineD3D once: R3 is on the ladder already")
        check(ids(decide(GameAnalysis(apis: [.openGL], engine: .unity), rules: adding)) == ["dxmt", "d3dmetal"]
              && ids(decide(GameAnalysis(apis: [.openGL], engine: .unity), rules: adding, d3dMetal: false)) == ["dxmt"], "added at the end, D3DMetal only where it is")
        // Where the interfaces leave no choice, a rule doesn't lead.
        let dx9Only = WayRules(changed: "2026-12-13T13:55:28Z", rules: [WayRule(id: "x", apisAll: [.d3d9], first: .dxmt)], origin: .app)
        check(decide(GameAnalysis(apis: [.d3d9], is64Bit: true), rules: dx9Only).from == .usual, "DirectX 9 alone: its own ladder, no rule leads it")
        check(decide(unreal427).keepsFirst && decide(nothing, hint: highballDXMT).keepsFirst && decide(control).keepsFirst
              && !decide(deadIsland).keepsFirst && !decide(unreal427, rules: nil).keepsFirst, "the sort orders behind a rule, a report, the files; not up to 0.3.8")
        let ladder = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt, arguments: ["-dx11"]), LaunchAttempt(graphics: .dxvk, arguments: ["-dx11"])]
        check(LaunchHealth.sorted(ladder, keepingFirst: true, bySort: ["dxvk -dx11": 8]).map(\.id) == ["d3dmetal", "dxvk -dx11", "dxmt -dx11"],
              "kept first, the rest by the sort")
        check(LaunchHealth.sorted(ladder, keepingFirst: false, bySort: ["dxvk -dx11": 8]).map(\.id).first == "dxvk -dx11", "…or all of it")

        // MARK: R6: only the closest kin
        func kind(_ version: String, _ apis: [String]) -> GameKind {
            GameKind(engine: "unreal", engineVersion: version, apis: apis, middleware: [], launcher: nil, antiCheat: false, bits: 64)
        }
        let proofs = ["abzu": StartEvidence.Proof(kind: kind("4.12", ["d3d11", "d3d12"]), worked: ["d3dmetal"]),
                      "di2": StartEvidence.Proof(kind: kind("4.25", ["d3d11", "d3d12"]), worked: ["dxmt -dx11"]),
                      "hogwarts": StartEvidence.Proof(kind: kind("4.27", ["d3d11", "d3d12"]), worked: ["d3dmetal"])]
        check(StartEvidence.sortScores(for: kind("4.27", ["d3d11", "d3d12"]), excluding: "mars", proofs: proofs) == ["d3dmetal": StartEvidence.SortScore(points: 8, games: 1)],
              "Deliver Us Mars learns from Hogwarts (4.27) only")
        check(StartEvidence.sortScores(for: kind("4.27", ["d3d11", "d3d12"]), excluding: "mars", proofs: proofs, closest: 1)["dxmt -dx11"]?.games == 1,
              "every kin, as up to 0.3.8: Dead Island 2 too")

        // MARK: The order with what the game learned (stateful)
        let fresh = GameID.steam(992_001)
        func ways(_ analysis: GameAnalysis, _ game: GameID, profile json: String? = nil, hint: SourceHint? = nil, rules: WayRules? = WayRules.builtIn,
                  sort: [String: Int] = [:]) -> LaunchHealth.StartWays {
            LaunchHealth.startWays(for: analysis, profile: json.flatMap(profile), hint: hint, game: game, preset: .automatic, sort: sort, rules: rules,
                                   d3dMetal: true, vulkanLayer: false, kosmicKrisp: false)
        }
        LaunchHealth.reset(fresh)
        let started = ways(unreal427, fresh, sort: ["dxvk -dx11": 20])
        check(started.attempts.map(\.id) == ["d3dmetal", "dxvk -dx11", "dxmt -dx11"] && started.rule == "R1" && started.bySort,
              "a new game: the rule's way first, its sort orders the rest")
        check(LaunchHealth.plan("Mars", attempts: started.attempts, index: 0, confirmed: false, analysis: unreal427, profile: nil, hint: nil, source: nil,
                                sortGames: 1, rule: started.rule).hasSuffix("now d3dmetal, its files match way rule R1"), "the plan names the rule")
        check(ways(deadIsland, fresh, sort: ["d3dmetal": 8]).attempts.first?.id == "d3dmetal" && ways(deadIsland, fresh, sort: ["d3dmetal": 8]).bySort,
              "where the first way is only the usual one, the sort may lead")
        check(ways(unreal427, fresh, profile: #"{"graphics": "dxvk", "source": "umu"}"#).attempts.first?.id == "dxvk -dx11"
              && ways(unreal427, fresh, profile: #"{"graphics": "dxvk", "source": "umu"}"#).rule == nil, "an untested profile over a rule")
        // Proven on a list from before the rules: it stays.
        let old = LaunchHealth.attempts(for: unreal427, profile: nil, d3dMetal: true, vulkanLayer: false, kosmicKrisp: false)
        LaunchHealth.confirm(fresh, old)
        check(ways(unreal427, fresh).attempts == old && ways(unreal427, fresh).rule == nil && LaunchHealth.current(fresh, old) == (0, true),
              "a way confirmed on this Mac stays over a rule")
        check(ways(unreal427, fresh, profile: #"{"graphics": "dxvk", "source": "mac"}"#).attempts.first?.id == "dxvk -dx11", "…a tested profile still goes first")
        LaunchHealth.reset(fresh)
        let hinted = LaunchHealth.attempts(for: deadIsland, profile: nil, hint: highballMetal, d3dMetal: true, vulkanLayer: false, kosmicKrisp: false)
        LaunchHealth.confirm(fresh, hinted)
        let kept = ways(deadIsland, fresh, hint: highballMetal)
        check(kept.attempts == hinted && kept.hint == .d3dmetal, "confirmed on the report's list up to 0.3.8: it stays, with its report")
        LaunchHealth.reset(fresh)
        LaunchHealth.recordStart(fresh, old)
        _ = LaunchHealth.advance(fresh, old)
        check(ways(unreal427, fresh).attempts == old && LaunchHealth.current(fresh, old).index == 1,
              "started on the old order, not proven: it keeps the order and how far it got")
        LaunchHealth.reset(fresh)

        // MARK: Anti-cheat: the rules change nothing
        check(WayRules.locked(GameAnalysis(apis: [.d3d11], antiCheat: ["Easy Anti-Cheat"]), profile: nil, blocked: false)
              && WayRules.locked(unreal427, profile: profile(#"{"ownAntiCheat": true}"#), blocked: false)
              && WayRules.locked(unreal427, profile: profile(#"{"antiCheatOnline": ["BattlEye"]}"#), blocked: false)
              && WayRules.locked(unreal427, profile: profile(#"{"antiCheat": []}"#), blocked: false)
              && WayRules.locked(unreal427, profile: nil, blocked: true), "locked: its files, its profile, a block")
        check(!WayRules.locked(unreal427, profile: profile(#"{"graphics": "dxmt"}"#), blocked: false), "…not a game without any")
        check(WayRules.forGame(WayRules.builtIn, locked: true) == nil && WayRules.forGame(WayRules.builtIn, locked: false) == WayRules.builtIn, "no rules for it")
        let guarded = GameID.steam(992_002)
        LaunchHealth.reset(guarded)
        let asBefore = ways(unreal427, guarded, hint: highballDXMT, rules: nil)
        check(ways(unreal427, guarded, hint: highballDXMT, rules: WayRules.forGame(WayRules.builtIn, locked: true)) == asBefore
              && asBefore.attempts.first?.id == "dxmt -dx11" && asBefore.rule == nil, "a locked game's ways stay as they were, report first")
        LaunchHealth.reset(guarded)

        // MARK: Ways from Mac reports on the ladder (docs/ENTWURF-SMARTER-START.md 3.2)
        // Red Dead Redemption 2's sort: DirectX 12 beside Vulkan, no DirectX 11. Its files keep the usual way alone; D3DMetal,
        // the one layer that draws its DirectX 12, comes on only where a report names it.
        let rdr = GameAnalysis(apis: [.d3d12, .vulkan], is64Bit: true)
        let pcgwMetal = SourceHint(graphics: .d3dmetal, directX: "12", source: "pcgw"), agwMetal = SourceHint(graphics: .d3dmetal)
        let reportGame = GameID.steam(992_003)
        LaunchHealth.reset(reportGame)
        check(ids(decide(rdr, hint: highballMetal)) == ["dxmt"], "the files alone: the usual way, and the report doesn't lead (R5)")
        let rdrWays = ways(rdr, reportGame, hint: highballMetal)
        check(rdrWays.attempts.map(\.id) == ["dxmt", "d3dmetal"]
              && rdrWays.reported == [LaunchHealth.ReportedWay(attempt: LaunchAttempt(graphics: .d3dmetal), source: "highball")],
              "a way a report names that the ladder lacks goes at its end")
        check(LaunchHealth.reportedLine("Red Dead", rdrWays.reported[0]) == "Red Dead: d3dmetal on its ladder as a later way, added: Highball names it",
              "…and the log says which report")
        let several = LaunchHealth.startWays(for: rdr, profile: nil, hint: highballDXMT, reports: [highballDXMT, pcgwMetal, agwMetal], game: reportGame,
                                             preset: .automatic, sort: [:], rules: WayRules.builtIn, d3dMetal: true, vulkanLayer: false, kosmicKrisp: false)
        check(several.attempts.map(\.id) == ["dxmt", "d3dmetal"] && several.reported.map(\.source) == ["pcgw"],
              "every report counts, each way once, named by the first source that has it")
        // One the ladder has is not put on twice.
        let deadIslandWays = ways(deadIsland, reportGame, hint: highballMetal)
        check(deadIslandWays.attempts == decide(deadIsland, hint: highballMetal).attempts && deadIslandWays.reported.isEmpty
              && deadIslandWays.attempts.filter { $0.graphics == .d3dmetal }.count == 1, "Dead Island 2: Highball's D3DMetal is on its ladder already")
        check(LaunchHealth.reportedWays([highballMetal, agwMetal], missingFrom: [LaunchAttempt(graphics: .dxmt)], analysis: rdr, d3dMetal: true).count == 1,
              "two reports naming one way: once")
        // The files' first way stays first, a rule's too.
        let wineFirst = WayRules(changed: "2026-12-13T13:55:28Z", rules: [WayRule(id: "old", engine: "unity", first: .wined3d)], origin: .app)
        let unity11 = GameAnalysis(apis: [.d3d11], engine: .unity, engineVersion: "2019.4", is64Bit: true)
        let ruled = ways(unity11, reportGame, hint: SourceHint(graphics: .dxvk, source: "highball"), rules: wineFirst)
        check(ruled.attempts.map(\.id) == ["wined3d", "dxmt", "d3dmetal", "dxvk"] && ruled.rule == "old",
              "a rule's first way stays first; the report's DXVK goes behind every way of the files")
        check(ways(rdr, reportGame, hint: highballMetal, sort: ["d3dmetal": 20]).attempts.map(\.id) == ["dxmt", "d3dmetal"],
              "…and what games of its sort proved doesn't move it up: the usual first way stays")
        let dx9and12 = GameAnalysis(apis: [.d3d9, .d3d12], is64Bit: true)
        check(ways(dx9and12, reportGame, hint: highballMetal).attempts.map(\.id) == ["wined3d", "d3dmetal"], "…WineD3D first for its Direct3D 9, D3DMetal behind it")
        // Where it doesn't fit, nothing comes on.
        let leftForDead = GameAnalysis(apis: [.d3d9], is64Bit: false)
        check(ways(leftForDead, reportGame, hint: highballDXMT).attempts.map(\.id) == ["wined3d"] && ways(leftForDead, reportGame, hint: highballDXMT).reported.isEmpty,
              "Left 4 Dead 2: Highball's DXMT has no Direct3D 9 of its own here (DXVK's, no device)")
        check(ways(rdr, reportGame, hint: SourceHint(graphics: .dxvk, source: "highball")).attempts.map(\.id) == ["dxmt"], "DXVK: no Direct3D 12")
        check(LaunchHealth.startWays(for: rdr, profile: nil, hint: highballMetal, game: reportGame, preset: .automatic, sort: [:], rules: WayRules.builtIn,
                                     d3dMetal: false, vulkanLayer: false, kosmicKrisp: false).attempts.map(\.id) == ["dxmt"], "D3DMetal only where the engine has it")
        check(!LaunchHealth.reportFits(.wined3d, GameAnalysis(apis: [.d3d11]), d3dMetal: true) && !LaunchHealth.reportFits(.automatic, GameAnalysis(), d3dMetal: true),
              "WineD3D and Automatic never: no report picks them")
        // A profile's layer and an anti-cheat: the ladder stays as it was.
        for json in [#"{"graphics": "dxmt", "source": "mac"}"#, #"{"graphics": "dxmt", "source": "umu"}"#] {
            check(ways(rdr, reportGame, profile: json, hint: highballMetal).attempts.map(\.id) == ["dxmt"] && ways(rdr, reportGame, profile: json, hint: highballMetal).reported.isEmpty,
                  "a profile naming a layer: no way from a report (\(json))")
        }
        check(ways(rdr, reportGame, profile: #"{"dllOverrides": {"dinput8": "native,builtin"}}"#, hint: highballMetal).attempts.map(\.id) == ["dxmt", "d3dmetal"],
              "…one without a layer: the reports' ways come on")
        let lockedWays = ways(rdr, guarded, hint: highballMetal, rules: WayRules.forGame(WayRules.builtIn, locked: true))
        check(lockedWays.attempts.map(\.id) == ["dxmt"] && lockedWays.reported.isEmpty, "an anti-cheat game: nothing from a report")
        LaunchHealth.reset(guarded)
        // Behind the ways the diagnosis added (LadderGrowth): what a game started on keeps its place.
        LadderGrowth.keep(LaunchAttempt(graphics: .wined3d), for: reportGame)
        check(ways(rdr, reportGame, hint: highballMetal).attempts.map(\.id) == ["dxmt", "wined3d", "d3dmetal"], "after the diagnosis' WineD3D")
        LaunchHealth.reset(reportGame)
        // What the game proved stays: a report coming, a report going.
        let filesOnly = ways(rdr, reportGame).attempts
        LaunchHealth.recordStart(reportGame, filesOnly)
        LaunchHealth.confirm(reportGame, filesOnly)
        let withReport = ways(rdr, reportGame, hint: highballMetal).attempts
        check(withReport.map(\.id) == ["dxmt", "d3dmetal"] && LaunchHealth.current(reportGame, withReport) == (0, true),
              "a report that comes later: the way confirmed on the ladder before stays confirmed")
        LaunchHealth.reset(reportGame)
        LaunchHealth.recordStart(reportGame, withReport)
        _ = LaunchHealth.advance(reportGame, withReport)
        LaunchHealth.confirm(reportGame, withReport)
        let reportGone = ways(rdr, reportGame)
        check(reportGone.attempts == withReport && LaunchHealth.current(reportGame, reportGone.attempts) == (1, true)
              && reportGone.reported == [LaunchHealth.ReportedWay(attempt: LaunchAttempt(graphics: .d3dmetal), source: nil)],
              "a report that goes: D3DMetal, proven here, stays on the ladder and confirmed")
        check(LaunchHealth.reportedLine("Red Dead", reportGone.reported[0]).hasSuffix("kept: a report named it when the game started on it"), "…and the log says so")
        check(LaunchHealth.startWays(for: rdr, profile: nil, hint: nil, game: reportGame, preset: .automatic, sort: [:], rules: WayRules.builtIn,
                                     d3dMetal: false, vulkanLayer: false, kosmicKrisp: false).attempts.map(\.id) == ["dxmt"],
              "…unless the engine has no D3DMetal any more")
        check(LaunchHealth.held(["dxmt", "wined3d"], beyond: [LaunchAttempt(graphics: .dxmt)], analysis: rdr, d3dMetal: true).isEmpty
              && LaunchHealth.held(["d3dmetal", "dxmt"], beyond: [LaunchAttempt(graphics: .dxmt)], analysis: rdr, d3dMetal: true).map(\.id) == ["d3dmetal"]
              && LaunchHealth.held(["dxvk", "dxmt"], beyond: [LaunchAttempt(graphics: .dxmt)], analysis: rdr, d3dMetal: true).isEmpty,
              "held: only what a report could have put there, wherever the saved order had it")
        LaunchHealth.reset(reportGame)
        // Started on the order its sort gave it ([b, a]) and confirmed on its first way; a report puts a way at the end later and
        // the sort says [a, b] by then: the game keeps [b, a] with the report's way behind it, and its confirmed way.
        LadderGrowth.keep(LaunchAttempt(graphics: .wined3d), for: reportGame)
        let sortOrder = ways(rdr, reportGame, sort: ["wined3d": 20])
        check(sortOrder.attempts.map(\.id) == ["wined3d", "dxmt"] && sortOrder.bySort, "its sort put WineD3D first")
        LaunchHealth.recordStart(reportGame, sortOrder.attempts)
        LaunchHealth.confirm(reportGame, sortOrder.attempts)
        let reportLater = ways(rdr, reportGame, hint: highballMetal)
        check(reportLater.attempts.map(\.id) == ["wined3d", "dxmt", "d3dmetal"] && reportLater.bySort
              && LaunchHealth.current(reportGame, reportLater.attempts) == (0, true),
              "a report's way after a sort's order: the order stays, the report's way behind it, WineD3D still confirmed")
        let noReport = ways(rdr, reportGame)
        check(noReport.attempts.map(\.id) == ["wined3d", "dxmt"] && noReport.bySort && LaunchHealth.current(reportGame, noReport.attempts) == (0, true),
              "…and without a report as before: the order it started on")
        LaunchHealth.recordStart(reportGame, reportLater.attempts)
        check(ways(rdr, reportGame, hint: highballMetal, sort: ["dxmt": 30]).attempts.map(\.id) == ["wined3d", "dxmt", "d3dmetal"]
              && LaunchHealth.current(reportGame, reportLater.attempts) == (0, true), "started with the report's way too: all of it stays")
        LaunchHealth.reset(reportGame)

        // MARK: The rules the profile store hands out
        let folder = TestDefaults.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let withRules = folder.appendingPathComponent("profiles-with-rules.json"), without = folder.appendingPathComponent("profiles-without.json")
        try? Data(#"{"formatVersion": 1, "generated": "2026-12-14T00:00:00Z", "games": {}, "wayRules": \#(document(r2b, changed: "\"2026-12-14T00:00:00Z\""))}"#.utf8).write(to: withRules)
        try? Data(#"{"formatVersion": 1, "generated": "2026-12-14T00:00:00Z", "games": {}}"#.utf8).write(to: without)
        let app = WayRules.decode(Data(document(r1).utf8), origin: .app)
        let listed = await ProfileStore(bundledURL: withRules, remoteURL: nil, appWayRules: app).wayRules()
        check(listed.origin == .list && listed.rules.map(\.id) == ["R2b"], "the list's rules, changed after the app's")
        let none = await ProfileStore(bundledURL: without, remoteURL: nil, appWayRules: app).wayRules()
        check(none == app, "a list without rules: the app's own")
        let bare = await ProfileStore(bundledURL: without, remoteURL: nil, appWayRules: nil).wayRules()
        check(bare == WayRules.builtIn, "neither: the built-in ones")

        // MARK: Remedies before the first start (files, dllsOff, on, avx)
        let reflexJSON = #"{"id": "reflex-module", "when": {"files": ["GfxPluginNVIDIAReflex.dll"]}, "then": {"dllsOff": ["nvapi64", "nvngx"], "on": ["dxmt", "dxvk"]}}"#
        let reflex = rule(reflexJSON)
        check(reflex == WayRule(id: "reflex-module", files: ["GfxPluginNVIDIAReflex.dll"], dllsOff: ["nvapi64", "nvngx"], on: [.dxmt, .dxvk])
              && reflex?.picksWay == false && reflex?.isRemedy == true, "the Reflex rule as the list writes it")
        check(WayRules.builtIn.rules.first { $0.id == "reflex-module" } == reflex, "…and as it is built in")
        check(rule(#"{"id": "x", "when": {"files": ["a.dll"]}, "then": {"avx": false}}"#)?.noAVX == true, "avx false alone is a remedy")
        check(rule(#"{"id": "x", "when": {"files": ["a.dll"]}, "then": {"first": "dxvk", "dllsOff": ["nvapi"], "on": ["dxvk"], "avx": false}}"#)
              .map { $0.picksWay && $0.isRemedy } == true, "a rule may pick a way and bring a remedy")
        for (json, why) in [
            (#"{"id": "x", "when": {"files": []}, "then": {"avx": false}}"#, "no file names"),
            (#"{"id": "x", "when": {"files": "a.dll"}, "then": {"avx": false}}"#, "a text for a list"),
            (#"{"id": "x", "when": {"files": ["a.dll", 3]}, "then": {"avx": false}}"#, "a number among the names"),
            (#"{"id": "x", "when": {"files": ["plugins/a.dll"]}, "then": {"avx": false}}"#, "a path"),
            (#"{"id": "x", "when": {"files": ["*.dll"]}, "then": {"avx": false}}"#, "a pattern"),
            (#"{"id": "x", "when": {"files": ["a?.dll"]}, "then": {"avx": false}}"#, "a pattern with ?"),
            (#"{"id": "x", "when": {"files": ["a[1].dll"]}, "then": {"avx": false}}"#, "a pattern with brackets"),
            (#"{"id": "x", "when": {"files": ["a\\b.dll"]}, "then": {"avx": false}}"#, "a Windows path"),
            (#"{"id": "x", "when": {"files": ["\#(String(repeating: "x", count: 65))"]}, "then": {"avx": false}}"#, "a name over 64 characters"),
            (#"{"id": "x", "when": {"files": ["1","2","3","4","5","6","7","8","9"]}, "then": {"avx": false}}"#, "nine names"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["nvapi64"]}}"#, "DLLs off without the layers"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["nvapi64"], "on": []}}"#, "DLLs off for no layer"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["nvapi64"], "on": ["dxmt", "metal4"]}}"#, "a layer it doesn't have"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"on": ["dxmt"], "avx": false}}"#, "layers without DLLs"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["d3d11"], "on": ["dxmt"]}}"#, "a Direct3D DLL"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["dxgi"], "on": ["dxmt"]}}"#, "DXGI"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["nvapi64", "kernel32"], "on": ["dxmt"]}}"#, "one system file among the allowed ones"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["NVAPI64"], "on": ["dxmt"]}}"#, "not the exact name"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["nvapi64.dll"], "on": ["dxmt"]}}"#, "with an ending"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": [], "on": ["dxmt"]}}"#, "an empty list of DLLs"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"avx": true}}"#, "AVX on"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"avx": 0}}"#, "AVX as a number"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"avx": "false"}}"#, "AVX as text"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"runtimes": ["vcrun2019"]}}"#, "runtimes: they install something"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"avx": false, "runtimes": ["vcrun2019"]}}"#, "runtimes beside a known remedy: the whole rule goes"),
            (#"{"id": "x", "when": {"bits": 64}, "then": {"avx": false, "env": {"A": "1"}}}"#, "an effect it doesn't know beside a known one"),
        ] {
            check(rule(json) == nil, "left out whole: \(why)")
        }
        for dll in WayRule.remedyDlls {
            check(rule(#"{"id": "x", "when": {"bits": 64}, "then": {"dllsOff": ["\#(dll)"], "on": ["dxvk"]}}"#) != nil, "allowed: \(dll)")
        }
        check(WayRule.remedyDlls.allSatisfy { !StartDiagnosis.graphicsModules.contains($0 + ".dll") && !$0.hasPrefix("d3d") && !$0.hasPrefix("dxgi") },
              "no allowed DLL is a graphics module")
        // The condition `files`: all the names, any case, only where the analysis has them.
        var sandrock = GameAnalysis(apis: [.d3d11], engine: .unity, is64Bit: true)
        sandrock.fileNames = ["gameassembly.dll", "gfxpluginnvidiareflex.dll", "unityplayer.dll"]
        var noModule = sandrock
        noModule.fileNames = ["gameassembly.dll", "unityplayer.dll"]
        var unknownNames = sandrock
        unknownNames.fileNames = nil
        check(reflex!.holds(for: sandrock, facts: GameFacts()), "the module is among its files: the rule holds")
        check(!reflex!.holds(for: noModule, facts: GameFacts()), "…not without it")
        check(!reflex!.holds(for: unknownNames, facts: GameFacts()), "…and not for an analysis without file names (kept before they were recorded)")
        let twoFiles = rule(#"{"id": "x", "when": {"files": ["UnityPlayer.dll", "gfxpluginnvidiareflex.DLL"]}, "then": {"avx": false}}"#)!
        check(twoFiles.holds(for: sandrock, facts: GameFacts()) && !twoFiles.holds(for: noModule, facts: GameFacts()), "every name must be there, whatever its case")
        let withEngine = rule(#"{"id": "x", "when": {"files": ["gfxpluginnvidiareflex.dll"], "engine": "unreal"}, "then": {"avx": false}}"#)!
        check(!withEngine.holds(for: sandrock, facts: GameFacts()), "the other conditions still count beside the names")
        // Remedies add up from every rule that holds; a rule with only a remedy never takes a way rule's place.
        let remedyList = WayRules(changed: "2026-12-21T00:00:00Z", rules: [reflex!, twoFiles, WayRules.builtIn.rules[0]], origin: .app)
        check(remedyList.remedies(sandrock, facts: GameFacts()).map(\.id) == ["reflex-module", "x"], "both remedy rules hold for it")
        check(remedyList.remedies(noModule, facts: GameFacts()).isEmpty, "none holds without the module")
        var unrealDX12 = GameAnalysis(apis: [.d3d12], engine: .unreal, engineVersion: "4.27", is64Bit: true)
        unrealDX12.fileNames = ["gfxpluginnvidiareflex.dll", "unityplayer.dll"]
        check(remedyList.match(unrealDX12, facts: GameFacts(), d3dMetal: true)?.id == "R1", "R1 still decides the way behind a remedy rule in front of it")
        check(remedyList.match(sandrock, facts: GameFacts(), d3dMetal: true) == nil, "a remedy rule alone picks no way")
        let decidedWith = decide(unrealDX12, rules: remedyList)
        check(ids(decidedWith).first == "d3dmetal", "the ladder is the way rule's, with the remedy rules in front (\(ids(decidedWith)))")
        check(ids(decide(sandrock, rules: remedyList)) == ids(decide(sandrock, rules: WayRules(changed: "2026-12-21T00:00:00Z", rules: [WayRules.builtIn.rules[0]], origin: .app))),
              "a remedy rule leaves a game's ladder as it was")
        // Which list counts: a newer list's remedy rule beats the built-in ones; an older list leaves the app's.
        let newerList = WayRules(changed: "2027-01-10T00:00:00Z", rules: [reflex!, rule(#"{"id": "later", "when": {"files": ["a.dll"]}, "then": {"avx": false}}"#)!], origin: .list)
        check(WayRules.pick(list: newerList, app: WayRules.builtIn).rules.map(\.id) == ["reflex-module", "later"], "a newer list's remedy rules come in")
        let olderList = WayRules(changed: "2026-12-01T00:00:00Z", rules: [rule(#"{"id": "stale", "when": {"files": ["a.dll"]}, "then": {"avx": false}}"#)!], origin: .list)
        let appCopy = WayRules(changed: WayRules.builtIn.changed, rules: WayRules.builtIn.rules, origin: .app)
        check(WayRules.pick(list: olderList, app: appCopy) == appCopy, "an older list doesn't replace the app's own rules: its remedy rule stays out")
        // The list as the signed profile list carries it: a rule an older version can't read costs only itself.
        let inList = WayRules.inProfileList(Data(#"{"formatVersion": 1, "games": {}, "wayRules": \#(document(r1 + ", " + reflexJSON + #", {"id": "future", "when": {"files": ["a.dll"]}, "then": {"runtimes": ["x"]}}"#))}"#.utf8))
        check(inList?.rules.map(\.id) == ["R1", "reflex-module"], "a rule with an effect this version doesn't know is left out, the others stay (\(inList?.rules.map(\.id) ?? []))")

        print(failures == 0 ? "WayRulesTest: all checks passed" : "WayRulesTest: \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

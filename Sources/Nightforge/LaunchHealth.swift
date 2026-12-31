import Foundation

/// One way to start a game: which layer draws its Direct3D, and what's added to its command line.
struct LaunchAttempt: Equatable {
    var graphics: GraphicsLayer
    /// "-dx11" and the like, for a game that would otherwise pick Direct3D 12.
    var arguments: [String] = []

    var id: String { ([graphics.rawValue] + arguments).joined(separator: " ") }
    var label: String { ([graphics.label] + arguments).joined(separator: " ") }
    var shortLabel: String { ([graphics.shortLabel] + arguments).joined(separator: " ") }
}

/// Self-healing launches. A game left on "Automatic" gets a list of ways to start it, best first,
/// from what its files reveal (GameAnalysis). The first start with each way is watched: a game that
/// ends within its first seconds without a picture moves on to the next way at once, one that ends soon
/// after its first picture takes the next way at its next start (`endedBriefly`), one that keeps running
/// keeps its way for good. Nightforge watches live when it can and otherwise looks at Steam's log of
/// when the game's processes started and ended, at the next launch.
enum LaunchHealth {
    /// A session this short counts as "didn't start" (crash, black window closed by the game).
    static let failureWindow: TimeInterval = 30

    /// A picture that stands less than this, from the curtain sinking for it to the last look that saw the
    /// game, proves no way: GTFO on D3DMetal showed 14 s of picture and was gone, without a Wine exception
    /// or a crash report (5.12.2026), and was taken for a start that worked. A minute is long enough for
    /// intro videos, a menu and a first level load, where such an end happens, and short enough that a player
    /// who looked around and quit through the game's own menu has usually been in longer. An end through
    /// Nightforge (Quit Game) is the player's whatever its timing (`earlyEnd`).
    static let briefPicture: TimeInterval = 60

    /// Running past its first seconds isn't working yet: an error box keeps a game running too
    /// (Mafia II's "PhysX SDK not initialized" for a minute, 31.10.2026 – confirmed, and the game
    /// page said "Runs great"). A way is confirmed once the game has drawn frames: DXMT and
    /// Nightforge's Vulkan layer (DXVK and Vulkan games) log the frame rate 10 s after the first
    /// one – the layer only where a Vulkan loader runs: Gcenx's engine, and under winecx
    /// KosmicKrisp's (DXVK's Direct3D 9). Where nothing logs frames (Wine's own Direct3D, DXVK on
    /// MoltenVK under winecx) or they don't count here (D3DMetal, `drewFrames`), a game still running
    /// after this long counts – once it has shown a picture (`showedPicture`, the curtain sank for its
    /// window). Without one it's still being watched: Overwatch sat there without a window at 0 % CPU on
    /// D3DMetal, and three minutes of that confirmed the way (1.11.2026). One that ends before, without a
    /// frame, stays unconfirmed – on the same way: what stopped it needn't be the graphics. And neither
    /// frames nor the three minutes count while the picture is younger than `briefPicture`: DXMT's first
    /// frame line comes 10 s after the first frame, before an end like GTFO's at 14 s.
    static let drawingWindow: TimeInterval = 180

    enum Verdict: Equatable {
        case working, ended, watching
    }

    /// `pictureFor`: how long the picture has stood (`pictureStood`); nil when there's no mark of it, then
    /// only the other two decide.
    static func verdict(drewFrames: Bool, showedPicture: Bool, running: Bool, ranFor: TimeInterval,
                        pictureFor: TimeInterval? = nil) -> Verdict {
        let stood = pictureFor.map { $0 >= briefPicture } ?? true
        if drewFrames && stood { return .working }
        if !running { return .ended }
        return ranFor >= drawingWindow && showedPicture && stood ? .working : .watching
    }

    /// What a watched start does to its way.
    enum Outcome: Equatable {
        case confirm
        /// Nothing against the way (yet).
        case keep
        /// It stopped working: watched again next time, on the same way.
        case unconfirm
        /// The graphics layer failed – or the way wasn't confirmed: on to the next one, as before.
        case nextWay
        /// A way not confirmed yet that showed its picture and ended soon after: not confirmed, and the next
        /// start takes the next way (`endedBriefly`). Nothing starts again by itself – the player may have
        /// closed the game.
        case nextStart
    }

    /// A start that ended within its first seconds. `playerQuit`: through Nightforge (Quit Game, Restart) –
    /// the player's end whatever its timing: nothing against the way (OxyRail, a few seconds on 1.11.2026), and no
    /// proof of it either before the picture stood `briefPicture` (`quitEnd`). `drew`: it showed a picture – the
    /// curtain sank for it (`showedPicture`) or it logged frames; `pictureFor`: how long that picture stood, nil when
    /// it isn't known, which an end in the first seconds takes as short.
    ///
    /// A picture that didn't stand `briefPicture` proves nothing: GTFO on D3DMetal drew for 14 s and was
    /// gone, with nothing in any log (5.12.2026), went into the record as a start that worked and was started
    /// that way again and again. Now a way not confirmed isn't confirmed by it and the next start takes the
    /// next way (`.nextStart`); a confirmed one loses its confirmation at the second such short end in a row,
    /// a single one takes nothing back. Only a graphics error moves on at once.
    ///
    /// Without a picture a way not confirmed yet moves on, a confirmed one only on evidence: a crash in the
    /// log or the second such short start in a row unconfirms it. One short start alone isn't evidence –
    /// Wine's own Direct3D and DXVK on MoltenVK under winecx log no frames, D3DMetal's don't count, and
    /// players start a game just to look (OxyRail, 22 s, 31.10.2026).
    ///
    /// `crashReport`: the game left a crash report since this start (`GameLog.crashReports`). A picture then
    /// proves no way, however long it stood and whoever ended the game: Dead Island 2 on D3DMetal crashed 21 s
    /// after its picture, its black window stayed, the player closed it after 172 s, and the way went into the
    /// record as proven (13.12.2026). A way not confirmed takes the next one at its next start, a confirmed one
    /// loses its confirmation.
    ///
    /// `stillPicture`: its picture stood still while it ran (StillPicture, LaunchHealth.stillPictureCounts) – the same as a
    /// crash report after the picture.
    ///
    /// `playerAtIt`: the player used a key, the mouse or the pad while the picture stood (HandsWatch). An end soon after
    /// the picture is then most likely theirs – through the game's own menu or ⌘Q, which Nightforge can't see – and a
    /// confirmed way keeps its confirmation until the `playersEnds`th such end in a row: God of War Ragnarök, proven on
    /// D3DMetal, was looked into and left through its menu twice within five minutes and lost its proof for it (24.12.2026).
    /// Not never: a game that goes by itself while the player skips its intro looks the same from outside.
    static func earlyEnd(trusted: Bool, graphicsFailed: Bool, crashed: Bool, drew: Bool, pictureFor: TimeInterval? = nil,
                         playerQuit: Bool = false, crashReport: Bool = false, stillPicture: Bool = false,
                         playerAtIt: Bool = false, shortEndsBefore: Int) -> Outcome {
        if (crashReport || stillPicture) && drew { return graphicsFailed ? .nextWay : trusted ? .unconfirm : .nextStart }
        if playerQuit { return drew && (pictureFor ?? 0) >= briefPicture ? .confirm : .keep }
        if graphicsFailed { return .nextWay }
        if drew {
            if let pictureFor, pictureFor >= briefPicture { return .confirm }
            if !trusted { return .nextStart }
            return shortEndsBefore + 1 >= (playerAtIt ? playersEnds : 2) ? .unconfirm : .keep
        }
        if !trusted { return .nextWay }
        return crashed || shortEndsBefore + 1 >= 2 ? .unconfirm : .keep
    }

    /// A confirmed way that ended in its first seconds with nothing against it (`.keep`: no picture, no
    /// crash, no graphics error) starts once more on the same way before the player is back in the
    /// library. ABZU on DXMT, 10.11.2026: 2 of 7 starts ended before Direct3D, the next start on the same
    /// way had a picture every time. Once only: a second such end counts (`earlyEnd`). Not for games that
    /// hand over to a launcher of their own or carry an anti-cheat: their processes go and come by design,
    /// and a start then would be a second copy.
    static func startsAgainQuietly(_ outcome: Outcome, alreadyAgain: Bool, ownLauncher: Bool, antiCheat: Bool) -> Bool {
        outcome == .keep && !alreadyAgain && !ownLauncher && !antiCheat
    }

    /// A start that ran past its first seconds, once its verdict is in: confirmed when it drew (or
    /// ran `drawingWindow`). Ending earlier without a picture changes nothing – no frames in the
    /// log says nothing on most layers; it isn't a short start either.
    static func afterFirstSeconds(_ verdict: Verdict) -> Outcome {
        switch verdict {
        case .working: return .confirm
        case .ended, .watching: return .keep
        }
    }

    /// A frame-rate line from one of the game's programs: it has drawn.
    static func drewFrames(in log: String, programs: Set<String>) -> Bool {
        drewFrames(FramePacing.logged(in: log, programs: programs))
    }

    /// Not D3DMetal's lines (wrapper/d3dmetal-pace.m), which are there for FramePacing. They come only where Nightforge
    /// holds a limit: the same game would prove its way after a minute with one and after three without. And a game that
    /// crashed keeps the frames it drew before. Dead Island 2 on D3DMetal drew for 21 s, then its black window stood until
    /// the player closed it after 172 s (13.12.2026): such a crash without a report would pass after the first minute while
    /// the player moves the mouse (StillPicture says nothing then). So D3DMetal keeps the curtain's picture and
    /// `drawingWindow`, as before it logged any.
    static func drewFrames(_ logged: [(layer: String, fps: Double, seconds: Double, slowest: Double, pauses: Int)]) -> Bool {
        logged.contains { $0.fps > 0 && $0.layer != FramePacing.d3dMetal }
    }

    /// The ways to try, in order. `d3dMetal`: the engine carries Apple's D3DMetal, the one way
    /// Direct3D 12 runs on a Mac. DirectX 11 tries DXMT and DXVK first, which run it better, and
    /// D3DMetal (which runs Direct3D 11 too) last. `hint`: a way other sources report working
    /// (AppleGamingWiki); it goes first where it fits the game (`hinted`) and the profile names no
    /// layer of its own.
    /// Without a profile or a report the game's files decide (`fromFiles`; `filesDecide: false`: the list
    /// from before they did, which ways already proven on it stay on).
    /// `rules`: the way rules of 0.4 (WayRules) – a rule over the files goes before a report, and a report only where the
    /// files show nothing (`decide`, WayOrder.swift). Nil: as up to 0.3.8, reports before the files and no way rules.
    /// A game with a DirectX 12 program of its own starts that one on D3DMetal (GameProgram, Control_DX12.exe).
    /// `kosmicKrisp`: under winecx DXVK's Direct3D 9 draws on KosmicKrisp (Engine.vulkanDriver).
    static func attempts(for analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint? = nil, rules: WayRules? = nil,
                         facts: GameFacts = GameFacts(), d3dMetal: Bool = Engine.d3dMetalReady,
                         vulkanLayer: Bool = Engine.vulkanLayerLoads, kosmicKrisp: Bool = Engine.kosmicKrispReady,
                         filesDecide: Bool = true) -> [LaunchAttempt] {
        decide(for: analysis, profile: profile, hint: hint, rules: rules, facts: facts, d3dMetal: d3dMetal, vulkanLayer: vulkanLayer,
               kosmicKrisp: kosmicKrisp, filesDecide: filesDecide).attempts
    }

    /// The ladder for a game whose first way `preferred` names (nil: none does), as the files' interfaces shape it.
    static func ways(_ analysis: GameAnalysis, first preferred: GraphicsLayer?, profile: GameProfile?, d3dMetal: Bool,
                     vulkanLayer: Bool, kosmicKrisp: Bool, filesDecide: Bool) -> [LaunchAttempt] {
        if analysis.usesD3D11, analysis.apis.contains(.d3d12), d3dMetal, preferred == .d3dmetal {
            // Measured to run better on DirectX 12 through D3DMetal than on DirectX 11: no -dx11 then.
            let arguments = analysis.preferD3D11Arguments
            return [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt, arguments: arguments),
                    LaunchAttempt(graphics: .dxvk, arguments: arguments)]
        }
        // A game whose files name no renderer may draw with Direct3D 9 after all: Wine's own Direct3D is its last
        // way then – without it no way could draw it (Alan Wake, 11.11.2026: D3DMetal, DXMT and DXVK, none of
        // which has a Direct3D 9 that gets a device here).
        // R3: a 32-bit game with Direct3D 9 beside 10/11 (Far Cry 3) may draw with 9 too: Wine's own Direct3D is on its ladder.
        let unknown = analysis.apis.isEmpty || (analysis.is64Bit == false && analysis.usesD3D9) ? [LaunchAttempt(graphics: .wined3d)] : []
        // … and an older 32-bit one draws with Direct3D 9 far more often than with 11: its ways first.
        if analysis.apis.isEmpty, analysis.is64Bit == false, preferred == nil, filesDecide {
            let old: [GraphicsLayer] = vulkanLayer || kosmicKrisp ? [.dxvk, .wined3d] : [.wined3d]
            let rest: [GraphicsLayer] = [.dxmt, .dxvk] + (d3dMetal ? [.d3dmetal] : [])
            return (old + rest.filter { !old.contains($0) }).map { LaunchAttempt(graphics: $0) }
        }
        if analysis.usesD3D11 || analysis.apis.isEmpty {
            let arguments = analysis.preferD3D11Arguments
            let first = preferred.flatMap { $0 == .d3dmetal && !d3dMetal ? nil : $0 } ?? Engine.defaultGraphics
            if first == .d3dmetal {
                // Apple's Direct3D 11 first (Control's DX11 build runs only there, 2.11.2026), then the usual two.
                return [LaunchAttempt(graphics: .d3dmetal, arguments: arguments), LaunchAttempt(graphics: .dxmt, arguments: arguments),
                        LaunchAttempt(graphics: .dxvk, arguments: arguments)] + unknown
            }
            let second: GraphicsLayer = first == .dxmt ? .dxvk : .dxmt
            var list = [LaunchAttempt(graphics: first, arguments: arguments), LaunchAttempt(graphics: second, arguments: arguments)]
            // D3DMetal is the last resort: Direct3D 12 for games that would pick it, Apple's Direct3D
            // 11 for the rest – Control's DX11 build ends at once on DXMT and DXVK (2.11.2026).
            if d3dMetal {
                list.append(LaunchAttempt(graphics: .d3dmetal))
            } else if !arguments.isEmpty {
                list.append(LaunchAttempt(graphics: first))
            }
            return list + unknown.filter { way in !list.contains { $0.graphics == way.graphics } }
        }
        if analysis.usesD3D9 {
            // Without Nightforge's Vulkan layer (winecx) DXVK never gets a device on MoltenVK – it
            // lacks geometryShader and shaderCullDistance: Wine's own Direct3D only, so an early end
            // can't move on to a way that can't work here (Mafia II, 1.11.2026). Unless KosmicKrisp
            // is there: it runs DXVK and takes the CPU load off (Mafia II on WineD3D: two threads at
            // ~95 %, every OpenGL call thunked in WoW64).
            return vulkanLayer || kosmicKrisp ? [LaunchAttempt(graphics: .dxvk), LaunchAttempt(graphics: .wined3d)]
                : [LaunchAttempt(graphics: .wined3d)]
        }
        if analysis.onlyD3D12, d3dMetal {
            return [LaunchAttempt(graphics: .d3dmetal)]
        }
        // DirectX 12 beside Vulkan or OpenGL and no DirectX 11 (Red Dead Redemption 2): a profile naming D3DMetal
        // starts there, the one layer that draws its DirectX 12, with the way the files take behind it. Up to
        // 29.11.2026 such a game took the default alone and the profile went unheard (worker A3b's finding). Only
        // the profile: the files alone keep the default here, and a DirectX 11 layer in a profile has nothing to
        // draw – Vulkan and OpenGL draw on MoltenVK and Apple's OpenGL whatever the layer.
        if analysis.apis.contains(.d3d12), profile?.graphics == .d3dmetal, d3dMetal {
            return [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: Engine.defaultGraphics)]
        }
        // Vulkan, OpenGL and Direct3D 12 have one way each; there's nothing to switch.
        return [LaunchAttempt(graphics: Engine.defaultGraphics)]
    }

    /// The layer a source's hint puts first, where it fits the game; nil where it doesn't. D3DMetal
    /// for a game with DirectX 11 (and maybe a DirectX 12 build), or one nothing was detected for –
    /// D3DMetal runs both – unless Nightforge knows the engine's DirectX 11 switch: Unreal's and
    /// Unity's DirectX 11 on DXMT is measured, a report from CrossOver doesn't beat that – one from a
    /// Mac database that says which game ran how does (`outranksEngineSwitch`: Hogwarts Legacy won't
    /// take -dx11). DXMT or DXVK for a game with DirectX 11. (Control: DirectX 11 crashed on DXMT and
    /// DXVK and runs on D3DMetal, 1./2.11.2026; every Mac source runs it on D3DMetal.)
    static func hinted(_ hint: SourceHint?, analysis: GameAnalysis, d3dMetal: Bool = Engine.d3dMetalReady) -> GraphicsLayer? {
        guard let hint, analysis.usesD3D11 || analysis.apis.isEmpty else { return nil }
        switch hint.graphics {
        case .d3dmetal:
            return d3dMetal && (analysis.preferD3D11Arguments.isEmpty || hint.outranksEngineSwitch) ? .d3dmetal : nil
        case .dxmt, .dxvk:
            return hint.graphics
        case .automatic, .wined3d:
            return nil
        }
    }

    /// The ways for a game, with a source's hint where it fits – unless the game already runs on a
    /// confirmed way of a list without it: a way that works isn't given up for someone else's report,
    /// nor for what the files say since they decide, nor for a way rule. One still looking for its way (started before the
    /// hint came, on the first run) takes the new list. `hint` in the result: the layer the list put
    /// first for it, nil when it didn't follow one.
    /// What decides the first start, strongest first: a profile tested on a Mac (`GameProfile.testedOnMac`), what
    /// the game learned on this Mac (a way confirmed here), a profile from elsewhere, then the way rules, reports and the
    /// files (`decide`; `rules` nil: reports before the files and no way rules, as up to 0.3.8).
    /// A tested profile is a start somebody watched draw on a Mac with this game: it stands even over a confirmed
    /// way – a new profile is a fix for what that way did (It Takes Two's D3DMetal, 9.11.2026). An untested one
    /// is somebody's guess for this game, better than a guess from its files, but a way this Mac saw draw beats
    /// it: a confirmed way on the list without the profile stays (the same rule as for a hint).
    static func attempts(for analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, game: GameID,
                         preset: GraphicsPreset, rules: WayRules? = nil, facts: GameFacts = GameFacts(),
                         d3dMetal: Bool = Engine.d3dMetalReady, vulkanLayer: Bool = Engine.vulkanLayerLoads,
                         kosmicKrisp: Bool = Engine.kosmicKrispReady) -> (attempts: [LaunchAttempt], hint: GraphicsLayer?) {
        let chosen = choose(analysis, profile: profile, hint: hint, game: game, preset: preset, rules: rules, facts: facts,
                            d3dMetal: d3dMetal, vulkanLayer: vulkanLayer, kosmicKrisp: kosmicKrisp)
        return (chosen.attempts, chosen.hint)
    }

    /// The list `attempts(for:…game:…)` picks, and how its first way was decided: nil where the game keeps a list it had
    /// before, for the way it proved on it.
    private struct Chosen {
        var attempts: [LaunchAttempt]
        var hint: GraphicsLayer?
        var decided: Decided?
        /// The profile's layer isn't listened to: the game has its own way, proven before the profile named one.
        var unheard = false
    }

    private static func choose(_ analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, game: GameID,
                               preset: GraphicsPreset, rules: WayRules?, facts: GameFacts, d3dMetal: Bool, vulkanLayer: Bool,
                               kosmicKrisp: Bool) -> Chosen {
        func byReports(_ profile: GameProfile?) -> Chosen {
            Self.byReports(analysis, profile: profile, hint: hint, game: game, preset: preset, rules: rules, facts: facts,
                           d3dMetal: d3dMetal, vulkanLayer: vulkanLayer, kosmicKrisp: kosmicKrisp)
        }
        if let profile, profile.graphics != nil, !profile.testedOnMac {
            var unheard = profile
            unheard.graphics = nil
            let own = byReports(profile)
            let learned = byReports(unheard)
            let (ownLadder, learnedLadder) = (ladder(own.attempts, preset: preset, profile: profile),
                                              ladder(learned.attempts, preset: preset, profile: unheard, hint: learned.hint))
            if ranOn(game, learnedLadder), peek(game, LadderGrowth.applied(ownLadder, game: game)) == nil {
                return Chosen(attempts: learned.attempts, hint: learned.hint, decided: learned.decided, unheard: true)
            }
            return own
        }
        return byReports(profile)
    }

    /// The list `decide` gives – unless the game confirmed a way on a list it had before (`ranOn`): the same without the report, the
    /// list as up to 0.3.8 with and without it (before the way rules), the one from before the files decided, or the one from
    /// before the engine had D3DMetal or KosmicKrisp: a way that works isn't given up for a new part either.
    private static func byReports(_ analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, game: GameID,
                                  preset: GraphicsPreset, rules: WayRules?, facts: GameFacts, d3dMetal: Bool, vulkanLayer: Bool,
                                  kosmicKrisp: Bool) -> Chosen {
        func decided(_ hint: SourceHint?, _ rules: WayRules?, filesDecide: Bool = true, without parts: [GraphicsLayer] = []) -> Decided {
            decide(for: analysis, profile: profile, hint: hint, rules: rules, facts: facts, d3dMetal: d3dMetal && !parts.contains(.d3dmetal),
                   vulkanLayer: vulkanLayer, kosmicKrisp: kosmicKrisp && !parts.contains(.dxvk), filesDecide: filesDecide)
        }
        let chosen = decided(hint, rules)
        let after = ladder(chosen.attempts, preset: preset, profile: profile, hint: chosen.report)
        var earlier = [decided(nil, rules)]
        if rules != nil { earlier += [decided(hint, nil), decided(nil, nil)] }
        earlier.append(decided(nil, nil, filesDecide: false))
        // … or from before a part of the engine came: D3DMetal, KosmicKrisp (DXVK's Direct3D 9), or both. Not from before the
        // layer a profile names was there: that one decides.
        for parts in [d3dMetal ? [.d3dmetal] : [], kosmicKrisp ? [.dxvk] : [], d3dMetal && kosmicKrisp ? [.d3dmetal, .dxvk] : []] as [[GraphicsLayer]]
        where !parts.isEmpty && !parts.contains(where: { $0 == profile?.graphics }) {
            earlier += [decided(hint, rules, without: parts), decided(nil, rules, without: parts)]
        }
        // Where a profile names a layer, only the diagnosis puts ways at the list's end; else reports do too (`startWays`).
        let heard = profile?.graphics != nil
        func isOn(_ list: [LaunchAttempt]) -> Bool {
            peek(game, LadderGrowth.applied(list, game: game)) != nil || !heard && savedLadder(game)?.starts(with: list.map(\.id)) == true
        }
        if !isOn(after) {
            let lists = earlier.filter { $0.attempts != chosen.attempts }
                .map { (list: $0, ladder: ladder($0.attempts, preset: preset, profile: profile, hint: $0.report)) }
                .filter { $0.ladder != after && ranOn(game, $0.ladder) }
            // The one it stands on as it is, the longest first; else one whose order its sort gave it – unless today's ways are
            // the same ones, or a profile orders them.
            let asItIs = lists.filter { isOn($0.ladder) }, most = asItIs.map(\.ladder.count).max()
            if let old = asItIs.first(where: { $0.ladder.count == most }) ?? (heard || ranOn(game, after) ? nil : lists.first) {
                return Chosen(attempts: old.list.attempts, hint: old.list.report, decided: nil)
            }
        }
        return Chosen(attempts: chosen.attempts, hint: chosen.report, decided: chosen)
    }

    /// The ways in the order the proofs of games of the same sort put them (StartEvidence.sortScores): more
    /// points first, the rest as they were. An order only – no way is ever left out for it.
    static func ordered(_ attempts: [LaunchAttempt], bySort points: [String: Int]) -> [LaunchAttempt] {
        guard attempts.contains(where: { (points[$0.id] ?? 0) != 0 }) else { return attempts }
        return attempts.enumerated()
            .sorted { a, b in
                let (pa, pb) = (points[a.element.id] ?? 0, points[b.element.id] ?? 0)
                return pa != pb ? pa > pb : a.offset < b.offset
            }
            .map(\.element)
    }

    /// A game's ways as Nightforge starts them (`startWays`).
    struct StartWays: Equatable {
        var attempts: [LaunchAttempt]
        var hint: GraphicsLayer?
        /// Games of its sort ordered them.
        var bySort: Bool
        /// The way rule that put the first way first, for the log; nil where none did.
        var rule: String?
        /// Ways Mac reports put at the ladder's end, which it lacked (`withReports`).
        var reported: [ReportedWay] = []
        /// Layers the way check moved behind the others for this game's first start (WayCheck).
        var avoided: Set<GraphicsLayer> = []
    }

    /// The ways for a game, with what games of its sort have proven on this Mac ordering them – after a profile and
    /// the game's own state (docs/ENTWURF-STARTREZEPT.md, stage 4), and with way rules below a rule, a report and the files:
    /// only games of the same engine version and interfaces count then (R6, StartEvidence.closestKin), and where a rule, a
    /// report or the files put the first way first it stays first (`Decided.keepsFirst`). A profile's layer
    /// stands; "Most compatible" has its own order; a game that has started on the list as it was keeps it; and
    /// one that has started on an order its sort gave it keeps that, whatever the sort has learned since and whatever
    /// way a report has put at its end since.
    /// `reports`: every Mac report for the game, in the order of the sources (nil: `hint` alone). A way one of them names that
    /// the ladder lacks goes at its end (`withReports`), with way rules only and where no profile names a layer.
    /// `avoid`: layers that don't work on this Mac as it is now (WayCheck). Their ways go behind its other ones for a game that has
    /// never started here; not for one with an anti-cheat (no rules for it), and it keeps the order it then starts on.
    static func startWays(for analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, reports: [SourceHint]? = nil, game: GameID,
                          preset: GraphicsPreset, sort points: [String: Int], rules: WayRules? = nil, facts: GameFacts = GameFacts(),
                          avoid: Set<GraphicsLayer> = [], d3dMetal: Bool = Engine.d3dMetalReady, vulkanLayer: Bool = Engine.vulkanLayerLoads,
                          kosmicKrisp: Bool = Engine.kosmicKrispReady) -> StartWays {
        var base = choose(analysis, profile: profile, hint: hint, game: game, preset: preset, rules: rules, facts: facts,
                          d3dMetal: d3dMetal, vulkanLayer: vulkanLayer, kosmicKrisp: kosmicKrisp)
        // Ways the diagnosis named that the files' ladder lacked (LadderGrowth), kept at its end.
        base.attempts = LadderGrowth.applied(base.attempts, game: game)
        // … and behind them the ways Mac reports name that it lacks (docs/ENTWURF-SMARTER-START.md 3.2), behind what games of
        // its sort order too: a report's way never comes before one of the files'. Not for a game whose way never changes by
        // itself (no rules for it), nor where a profile names a layer: as for the reports' first way.
        var reported: [ReportedWay] = []
        let named = base.unheard ? nil : profile?.graphics
        if rules != nil, named == nil {
            reported = withReports(base.attempts, reports: reports ?? hint.map { [$0] } ?? [], saved: savedLadder(game),
                                   analysis: analysis, d3dMetal: d3dMetal).added
        }
        let extra = reported.map(\.attempt)
        let full = base.attempts + extra
        let rule = base.decided?.rule
        guard named == nil, preset != .compatible, full.count > 1 else {
            return StartWays(attempts: full, hint: base.hint, bySort: false, rule: rule, reported: reported)
        }
        if peek(game, full) != nil {
            return StartWays(attempts: full, hint: base.hint, bySort: false, rule: rule, reported: reported)
        }
        let ids = full.map(\.id)
        func leads(_ list: [LaunchAttempt]) -> Bool { list.first?.graphics == base.attempts.first?.graphics }
        func ways(_ list: [LaunchAttempt], bySort: Bool) -> StartWays {
            StartWays(attempts: list, hint: leads(list) ? base.hint : nil, bySort: bySort, rule: leads(list) ? rule : nil, reported: reported)
        }
        // The order the game started on: its own ways (the files', the rules', the diagnosis') in another order, behind them
        // the reports' ways it had then (`held`, first in `extra`) or none. A report's way that came on since goes behind them
        // all, so the game keeps its order and how far it got, a way confirmed on it too.
        let baseIDs = base.attempts.map(\.id)
        if let kept = savedLadder(game), kept != ids, kept.count >= baseIDs.count {
            let head = Array(kept.prefix(baseIDs.count)), tail = Array(kept.dropFirst(baseIDs.count))
            if Set(head) == Set(baseIDs), extra.map(\.id).starts(with: tail) {
                return ways(head.compactMap { id in base.attempts.first { $0.id == id } } + extra, bySort: true)
            }
        }
        let own = sorted(base.attempts, keepingFirst: base.decided?.keepsFirst ?? false, bySort: points)
        if !avoid.isEmpty, rules != nil, savedLadder(game) == nil {
            // Among the game's own ways only, the reports' stay behind them all: else the order wouldn't be known again above.
            let moved = avoiding(avoid, own)
            if moved != own {
                var result = ways(moved + extra, bySort: false)
                result.avoided = avoid.intersection(own.map(\.graphics))
                return result
            }
        }
        let sorted = own + extra
        return ways(sorted, bySort: sorted != full)
    }

    /// `startWays` as a tuple, for what asked before there were way rules.
    static func attempts(for analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, game: GameID,
                         preset: GraphicsPreset, sort points: [String: Int], rules: WayRules? = nil, facts: GameFacts = GameFacts(),
                         d3dMetal: Bool = Engine.d3dMetalReady, vulkanLayer: Bool = Engine.vulkanLayerLoads,
                         kosmicKrisp: Bool = Engine.kosmicKrispReady) -> (attempts: [LaunchAttempt], hint: GraphicsLayer?, bySort: Bool) {
        let ways = startWays(for: analysis, profile: profile, hint: hint, game: game, preset: preset, sort: points, rules: rules,
                             facts: facts, d3dMetal: d3dMetal, vulkanLayer: vulkanLayer, kosmicKrisp: kosmicKrisp)
        return (ways.attempts, ways.hint, ways.bySort)
    }

    /// The ways in the order a preset tries them. "Most compatible" starts with the safest: the
    /// layer a profile names (tested on a Mac) or else the one a source's hint put first (`hint`, as
    /// `GameInsight.hint` has it), then Wine's own Direct3D, DXVK, DXMT, D3DMetal.
    /// A list in another order is a list of its own: switching starts it over.
    static func ladder(_ attempts: [LaunchAttempt], preset: GraphicsPreset, profile: GameProfile?,
                       hint: GraphicsLayer? = nil) -> [LaunchAttempt] {
        guard preset == .compatible else { return attempts }
        let safest: [GraphicsLayer] = [.wined3d, .dxvk, .dxmt, .d3dmetal]
        let first = profile?.graphics ?? hint
        let tested = attempts.firstIndex { $0.graphics == first }
        func rank(_ index: Int) -> Int {
            index == tested ? -1 : safest.firstIndex(of: attempts[index].graphics) ?? safest.count
        }
        return attempts.indices.sorted { (rank($0), $0) < (rank($1), $1) }.map { attempts[$0] }
    }

    private struct State: Codable {
        /// The attempts' ids when this was saved; a different list starts over.
        var ladder: [String]
        var index = 0
        /// The current way has worked once.
        var confirmed = false
        /// How: `proof` – it drew, or ran `drawingWindow`. nil: confirmed before that counted (it
        /// ran 30 s, which an error box does too) – checked again at its next start, and no
        /// "Runs great" until then.
        var proof: Int?
        /// Starts of the confirmed way in a row that ended within their first seconds without a
        /// picture and without an error, or soon after their picture (earlyEnd).
        var shortEnds: Int?
        /// The first way that showed a picture and ended soon after (`endedBriefly`), while the ways after it
        /// are tried: a second one ending so sends the game back to it.
        var pictured: Int?
        /// The ways that had their start since the last one that ran: ended soon after a picture, or failed. What
        /// `endedBriefly` still has to try is every other.
        var tried: [Int]?
        /// The ways the cause of a failed start rules out (NextStart.ruledOut): `endedBriefly` passes them over. Guardians of
        /// the Galaxy, 22.12.2026: it had just said that it needs DirectX 12, ran on D3DMetal, was left after 58 s – and its next
        /// start was to be DXVK's.
        var ruledOut: [Int]?
        /// The way was confirmed made of something else (`recipeChanged`): one end that says little is counted as for a
        /// confirmed way, not answered with the next one.
        var stood: Bool?
        /// When the player last said "isn't starting" on this way, not proven, while the game was still at work: the next such
        /// word counts (`endedWithoutPicture`).
        var notStarting: Date?
        /// When the current, unconfirmed way was last started.
        var startedAt: Date?
        /// What the way was made of when it was confirmed (step E4 of docs/ENTWURF-STARTREZEPT.md 3.3): its
        /// proof holds for that start (`holds`). nil: confirmed before recipes were kept here (up to
        /// 14.11.2026), or by Steam's log alone (`review`) – then it holds for whatever the way is started with.
        var recipe: StartRecipe?

        var trusted: Bool { confirmed && proof == LaunchHealth.proof }
        /// What an end without a word against the way is judged by (`earlyEnd`).
        var counts: Bool { trusted || stood == true }

        mutating func hadItsStart(_ way: Int) { tried = Set(tried ?? []).union([way]).sorted() }
        /// `way` showed a picture: ruled out all the same, the cause was read wrongly, and none is any more.
        mutating func drew(on way: Int) { if ruledOut?.contains(way) == true { ruledOut = nil } }
    }

    /// The kind of confirmation that counts (since 31.10.2026).
    static let proof = 2

    private static func key(_ game: GameID) -> String { "launchHealth.\(game.key)" }

    /// What's saved for the game, if it holds for `ladder`: the same ways, or the same with more
    /// added at the end – D3DMetal as every DirectX 11 game's last way (2.11.2026) mustn't make a
    /// game that learned DXVK start over on DXMT. Any other change starts over.
    private static func saved(_ game: GameID, for ladder: [String]) -> State? {
        guard let data = UserDefaults.standard.data(forKey: key(game)),
              var state = try? JSONDecoder().decode(State.self, from: data),
              state.ladder == ladder || (!state.ladder.isEmpty && ladder.starts(with: state.ladder))
        else { return nil }
        state.ladder = ladder
        return state
    }

    private static func load(_ game: GameID, _ attempts: [LaunchAttempt]) -> State {
        let ladder = attempts.map(\.id)
        if let state = saved(game, for: ladder) { return state }
        var state = State(ladder: ladder)
        // Up to 0.2: only "DXMT failed, DXVK from now on" was remembered.
        let legacy = "health.dxmtFailed.\(game.key)"
        if UserDefaults.standard.bool(forKey: legacy), let dxvk = attempts.firstIndex(where: { $0.graphics == .dxvk }) {
            state.index = dxvk
        }
        UserDefaults.standard.removeObject(forKey: legacy)
        UserDefaults.standard.removeObject(forKey: "health.launch.\(game.key)")
        return state
    }

    private static func save(_ game: GameID, _ state: State) {
        if let data = try? JSONEncoder().encode(state) { UserDefaults.standard.set(data, forKey: key(game)) }
    }

    /// The list the game's state was saved for, whatever list is asked about now; nil when it has none.
    static func savedLadder(_ game: GameID) -> [String]? {
        UserDefaults.standard.data(forKey: key(game)).flatMap { try? JSONDecoder().decode(State.self, from: $0) }?.ladder
    }

    /// The way to start the game now.
    static func current(_ game: GameID, _ attempts: [LaunchAttempt]) -> (index: Int, confirmed: Bool) {
        let state = load(game, attempts)
        return (min(state.index, max(attempts.count - 1, 0)), state.trusted)
    }

    /// How it stands without touching what's saved: nil when the game hasn't been started this way yet.
    static func peek(_ game: GameID, _ attempts: [LaunchAttempt]) -> (index: Int, confirmed: Bool)? {
        guard let state = saved(game, for: attempts.map(\.id)) else { return nil }
        return (min(state.index, max(attempts.count - 1, 0)), state.trusted)
    }

    /// Whether the game has a way that ran on this list: confirmed, or confirmed until its recipe changed (`recipeChanged`).
    /// On the list as it was, in the order its sort gave it, or with the ways that came to its end since: `startWays` has the
    /// list that way again.
    private static func ranOn(_ game: GameID, _ attempts: [LaunchAttempt]) -> Bool {
        let ids = attempts.map(\.id)
        guard let had = savedLadder(game), !ids.isEmpty else { return false }
        return saved(game, for: Set(had.prefix(ids.count)) == Set(ids) ? had : ids)?.counts == true
    }

    static func recordStart(_ game: GameID, _ attempts: [LaunchAttempt], at date: Date = Date()) {
        var state = load(game, attempts)
        state.startedAt = date
        save(game, state)
    }

    /// The start went to another company's launcher (StarterWait, package 7): Steam's log at the next Play says nothing of
    /// the way then – the launcher, not the game, ran or ended – so it isn't reviewed (`review`). A game the launcher starts
    /// again is watched live, as at any start; the way stays where it is.
    static func handedToStarter(_ game: GameID, _ attempts: [LaunchAttempt]) {
        guard !attempts.isEmpty else { return }
        var state = load(game, attempts)
        guard state.startedAt != nil else { return }
        state.startedAt = nil
        save(game, state)
    }

    /// `recipe`: what the start that proved the way was made of; without one what is kept stays.
    /// `way`: the way that start was on: nothing is proven once the game's way has moved on since, by a newer start or a
    /// layer chosen by hand. Nil: the one the game is on.
    static func confirm(_ game: GameID, _ attempts: [LaunchAttempt], way: String? = nil, recipe: StartRecipe? = nil) {
        var state = load(game, attempts)
        if let way, !attempts.indices.contains(state.index) || attempts[state.index].id != way { return }
        GameResolution.screenSeen(game)  // also where the curtain never sank for it
        state.confirmed = true
        state.drew(on: state.index)
        state.proof = proof
        state.shortEnds = nil
        state.pictured = nil
        state.tried = nil
        state.stood = nil
        state.notStarting = nil
        state.startedAt = nil
        if let recipe { state.recipe = recipe }
        save(game, state)
    }

    /// Whether the confirmed way's proof holds for a start made of `recipe` (step E4): a way is proven for
    /// what it was started with, not for its graphics layer alone – It Takes Two ran on D3DMetal with the
    /// PhysX update loader off and crashed there with it on (10.11.2026). The same start, whatever led to it
    /// (StartRecipe.startsLike); and a way confirmed without a recipe on record holds for any, so what was
    /// proven before 14.11.2026 keeps its value.
    static func holds(_ game: GameID, _ attempts: [LaunchAttempt], for recipe: StartRecipe) -> Bool {
        guard let with = load(game, attempts).recipe else { return true }
        return with.startsLike(recipe)
    }

    /// What a start decides by that touches no proof: whether the way ran here (`counts`: proven, or was until its recipe
    /// changed) and the recipe it was proven with (nil: none on record). `way`: the way this start is on
    /// (LaunchAttempt.id). A layer chosen by hand may be another than the one the list proved, and that proof says nothing
    /// of it: Deliver Us Mars, proven on D3DMetal, was chosen on DXMT, kept Apple's nvapi64 and hung in Streamline's
    /// start (22.12.2026). Reads only.
    static func provenWith(_ game: GameID, _ attempts: [LaunchAttempt], way: String) -> (counts: Bool, recipe: StartRecipe?) {
        guard !attempts.isEmpty else { return (false, nil) }
        let state = load(game, attempts)
        guard attempts.indices.contains(state.index), attempts[state.index].id == way else { return (false, nil) }
        return (state.counts, state.recipe)
    }

    /// A confirmed way with no recipe on record takes one, so that `holds` means something from its next
    /// start on, not only after a start that confirms it again: what the start record says it worked with
    /// (`recorded`, StartEvidence.Proof.workedWith), else the recipe of the start about to happen
    /// (`starting`). It Takes Two on 15.11.2026: proven before recipes were kept here, started with a profile
    /// that changed its DLLs, and taken for proven – a start of 40 s with a picture confirms nothing on
    /// D3DMetal, whose frames don't count (`drewFrames`), so no recipe ever came. A way not confirmed, or one with a recipe
    /// already, stays as it is.
    static func adoptRecipe(_ game: GameID, _ attempts: [LaunchAttempt], recorded: StartRecipe?, starting: StartRecipe) {
        var state = load(game, attempts)
        guard state.trusted, state.recipe == nil else { return }
        state.recipe = recorded ?? starting
        save(game, state)
    }

    /// Whether an end without a word against the way is judged as a proven one's: it is proven, or was until its recipe
    /// changed (`recipeChanged`).
    static func counts(_ game: GameID, _ attempts: [LaunchAttempt]) -> Bool { load(game, attempts).counts }

    /// How many starts of the confirmed way in a row ended early without a picture or an error.
    static func shortEnds(_ game: GameID, _ attempts: [LaunchAttempt]) -> Int { load(game, attempts).shortEnds ?? 0 }

    /// Counts such a start – or starts over after one whose picture stood, or that ran past its first seconds.
    static func noteStart(_ game: GameID, _ attempts: [LaunchAttempt], short: Bool) {
        var state = load(game, attempts)
        state.shortEnds = short ? (state.shortEnds ?? 0) + 1 : nil
        save(game, state)
    }

    /// A confirmed way that stopped working (`earlyEnd`): it keeps its place and is watched again
    /// at the next start.
    static func unconfirm(_ game: GameID, _ attempts: [LaunchAttempt]) {
        var state = load(game, attempts)
        state.confirmed = false
        state.proof = nil
        state.shortEnds = nil
        state.recipe = nil
        state.stood = nil
        save(game, state)
    }

    /// A confirmed way about to start made of something else (`holds`): it has to prove itself again and is watched like
    /// any other, but it ran here before. A player who leaves through the game's menu within a minute of the first start
    /// after a new profile doesn't lose it for that (`endedBriefly`).
    static func recipeChanged(_ game: GameID, _ attempts: [LaunchAttempt]) {
        unconfirm(game, attempts)
        var state = load(game, attempts)
        state.stood = true
        save(game, state)
    }

    /// Moves on to the next way – the next one that answers what the game said (`failure`), if there is
    /// one. False when no way is left: then the list starts over next time.
    ///
    /// `locked`: a game with an anti-cheat or a cheat protection of its own (NextStart.handsOff) never changes
    /// its way by itself – another graphics layer under it may look like tampering, and the player's account is
    /// at stake (docs/ENTWURF-MENUES.md, choice 4). The way only loses its proof; false, nothing to move on to.
    @discardableResult
    static func advance(_ game: GameID, _ attempts: [LaunchAttempt], answering failure: StartFailure? = nil,
                        locked: Bool = false) -> Bool {
        var state = load(game, attempts)
        state.startedAt = nil
        state.confirmed = false
        state.proof = nil
        state.recipe = nil
        state.stood = nil
        state.notStarting = nil
        if locked {
            save(game, state)
            return false
        }
        let following = Array(attempts.indices.dropFirst(state.index + 1))
        let next = following.first { failure?.answered(by: attempts[$0]) ?? true } ?? following.first
        // With no way left: back to one that at least showed a picture, if the game isn't on it.
        let back = state.pictured.flatMap { $0 != state.index && attempts.indices.contains($0) ? $0 : nil }
        // The way that showed a picture failed without one now: it's no way to go back to.
        if state.pictured == state.index { state.pictured = nil }
        // Round to the first: every way had its start.
        if next == nil, back == nil {
            state.tried = nil
            state.ruledOut = nil
        } else {
            state.hadItsStart(state.index)
        }
        state.index = next ?? back ?? 0
        save(game, state)
        return next != nil
    }

    /// Moves on to the way at `index`, picked by the caller (NextStart.Step.way) – what `advance` does with
    /// a way of its own choice. An index outside the list changes nothing. `ruledOut`: the ways the failed start's cause
    /// rules out (NextStart.ruledOut), kept with those known before.
    static func advance(_ game: GameID, _ attempts: [LaunchAttempt], to index: Int, ruledOut: [Int] = [], locked: Bool = false) {
        guard !locked, attempts.indices.contains(index) else { return }
        var state = load(game, attempts)
        state.startedAt = nil
        state.confirmed = false
        state.proof = nil
        state.shortEnds = nil
        state.recipe = nil
        state.stood = nil
        state.notStarting = nil
        if state.pictured == state.index { state.pictured = nil }
        state.hadItsStart(state.index)
        // Among them one that showed a picture: the cause was read wrongly (`State.drew`), it rules out nothing.
        if !ruledOut.isEmpty, state.pictured.map(ruledOut.contains) != true {
            state.ruledOut = Set(state.ruledOut ?? []).union(ruledOut).sorted()
        }
        state.index = index
        save(game, state)
    }

    /// The way that showed a picture while the ways after it were tried (`endedBriefly`), if the game isn't
    /// on it now: where it goes back to when none is left.
    static func picturedWay(_ game: GameID, _ attempts: [LaunchAttempt]) -> Int? {
        let state = load(game, attempts)
        return state.pictured.flatMap { $0 != state.index && attempts.indices.contains($0) ? $0 : nil }
    }

    /// How many ends in a row soon after a picture, on the one way not ruled out, until the others get a start all the same.
    static let doubt = 4

    /// How many ends in a row soon after a picture take a proven way's proof when the player was at the controls each time
    /// (`earlyEnd`, `playerAtIt`); two when nobody was.
    static let playersEnds = 4

    /// What a start that ended soon after its picture did to the game's ways (`endedBriefly`).
    enum BriefEnd: Equatable {
        /// A confirmed way's first such end, or a first "isn't starting" with the game still at work: noted, nothing changes.
        case counted
        /// Its second in a row: not confirmed any more, watched again on the same way.
        case unconfirmed
        /// The next start takes the way at this index.
        case next(Int)
        /// A second way ended so: back to the first that showed a picture.
        case back(Int)
        /// No other way to take, or every one had its start: this one stays.
        case stays
        /// The game's way has moved on since this start began.
        case ignored
    }

    /// A start on `way` showed its picture and ended soon after, not through Nightforge (`earlyEnd`).
    ///
    /// The wandering ends: when a second way ends so, the cause is hardly the graphics layer – a server, a
    /// game that closes itself, a player who quits through the game's menu – and the game goes back to the
    /// first way that showed a picture, the best of the list that did. Ends so again there, the ways that had no
    /// start yet get theirs, one each, and from each it goes back. With all of them tried it stays there, and the second
    /// such end in a row begins the round again: a way that works may have been left too early itself. Up to 20.12.2026
    /// it stayed for good after the second way, and a game that runs on its third alone never got there
    /// (tests/StartJourneyTest). It isn't confirmed until it stands past `briefPicture`.
    ///
    /// A crash report or a still picture is the way's own failure, no player's choice: such a way is none to go back to,
    /// the next one without a start yet follows, and with every way tried the round begins again at once.
    ///
    /// Ways the cause of an earlier failed start rules out (`State.ruledOut`) are passed over. With no other left the game
    /// stays where it drew – crash report or not, there is nowhere better – until the `doubt`th such end in a row: the round
    /// that begins then has every way again, so that a cause read wrongly isn't the last word.
    ///
    /// `playerAtIt`: the player was at the controls while the picture stood (HandsWatch) – a way that ran here keeps its
    /// standing longer for it (`earlyEnd`). Nothing changes for a way not proven: GTFO's end looked no different.
    static func endedBriefly(_ game: GameID, _ attempts: [LaunchAttempt], way: String, locked: Bool = false,
                             crashReport: Bool = false, stillPicture: Bool = false, playerAtIt: Bool = false) -> BriefEnd {
        var state = load(game, attempts)
        guard attempts.indices.contains(state.index), attempts[state.index].id == way else { return .ignored }
        state.startedAt = nil
        state.notStarting = nil
        state.drew(on: state.index)
        let failed = crashReport || stillPicture, shortEnds = (state.shortEnds ?? 0) + 1
        let outcome = earlyEnd(trusted: state.trusted || (state.counts && !failed), graphicsFailed: false, crashed: false, drew: true,
                               crashReport: crashReport, stillPicture: stillPicture, playerAtIt: playerAtIt, shortEndsBefore: shortEnds - 1)
        if outcome == .keep {
            state.shortEnds = shortEnds
            save(game, state)
            return .counted
        }
        state.confirmed = false
        state.proof = nil
        state.shortEnds = nil
        state.recipe = nil
        state.stood = nil
        if outcome == .unconfirm {
            save(game, state)
            return .unconfirmed
        }
        if locked {
            save(game, state)
            return .stays
        }
        let from = state.index
        state.hadItsStart(from)
        if failed, state.pictured == from { state.pictured = nil }
        if let first = state.pictured, first != from, attempts.indices.contains(first) {
            state.index = first
            save(game, state)
            return .back(first)
        }
        // The ways after it first, then those before it: a proven way that stopped working has some.
        let others = Array(attempts.indices.dropFirst(from + 1)) + Array(attempts.indices.prefix(from))
        let open = others.filter { state.ruledOut?.contains($0) != true }, onlyRuledOut = open.isEmpty && !others.isEmpty
        var next = open.first { state.tried?.contains($0) != true }
        if next == nil {
            if onlyRuledOut ? shortEnds >= doubt : failed || shortEnds >= 2 {
                // One passed over that had no start yet comes first, one each time: only its start can tell.
                next = others.first { state.tried?.contains($0) != true }
                if next == nil {
                    state.tried = [from]
                    next = open.first ?? others.first
                }
                state.ruledOut = nil
            } else {
                state.shortEnds = shortEnds
            }
        }
        if !failed { state.pictured = from }
        if let next { state.index = next }
        save(game, state)
        return next.map { .next($0) } ?? .stays
    }

    /// A start that never came to a picture and can't be judged in the start loop any more: the player answered the
    /// curtain's "isn't starting?" with Quit Game (`saidNotStarting`), or a proven way – whose picture nobody waits for
    /// (`waitsForPicture`) – ended soon without one. As in the first seconds (`earlyEnd`): a way not proven gives its place
    /// to the next, a proven one loses its proof at the second such end in a row. Up to 20.12.2026 neither said anything
    /// about the way, and a proven way that hung after an update was started again and again.
    ///
    /// `stillWorking`: the player's word, with nothing seen that says the game stood (PictureWatch.idles). The curtain asks
    /// after a minute, and a game that builds its shaders has taken 156 s to its first picture: on a way not proven the first
    /// such word is only noted, the second in a row on it counts. A picture between them starts that over.
    static func endedWithoutPicture(_ game: GameID, _ attempts: [LaunchAttempt], way: String, locked: Bool = false,
                                    stillWorking: Bool = false) -> BriefEnd {
        var now = load(game, attempts)
        guard attempts.indices.contains(now.index), attempts[now.index].id == way else { return .ignored }
        let word = stillWorking ? UserDefaults.standard.object(forKey: notStartingKey(game)) as? Date : nil
        switch earlyEnd(trusted: now.counts, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: now.shortEnds ?? 0) {
        case .keep:
            noteStart(game, attempts, short: true)
            return .counted
        case .unconfirm:
            unconfirm(game, attempts)
            // Not proven from here, and the player has said it on this way before: the next word counts.
            now = load(game, attempts)
            now.notStarting = word
            save(game, now)
            return .unconfirmed
        case .confirm, .nextWay, .nextStart:
            if let word, now.notStarting.map({ pictureDate(game, since: $0) != nil }) ?? true {
                now.notStarting = word
                save(game, now)
                return .counted
            }
            // Past the last one: first a way the starts passed over, the diagnosis having named a later one.
            let passedOver = now.index + 1 < attempts.count || now.pictured != nil ? nil
                : attempts.indices.first { $0 != now.index && now.tried?.contains($0) != true }
            if let passedOver { advance(game, attempts, to: passedOver, locked: locked) } else { advance(game, attempts, locked: locked) }
            let next = current(game, attempts).index
            return next == now.index ? .stays : .next(next)
        }
    }

    /// Games whose way is confirmed, with that way's id: what they ran well with so far
    /// (EngineRollback starts from it).
    static func confirmedWays(_ defaults: UserDefaults = .standard) -> [GameID: String] {
        var ways: [GameID: String] = [:]
        for (key, value) in defaults.dictionaryRepresentation() where key.hasPrefix("launchHealth.") {
            let stored = String(key.dropFirst("launchHealth.".count))
            // Only store keys ("steam.570"): the bare app IDs GameIDMigration left behind are older copies.
            guard Int(stored) == nil, let game = GameID(key: stored), let data = value as? Data,
                  let state = try? JSONDecoder().decode(State.self, from: data), state.trusted,
                  state.ladder.indices.contains(state.index)
            else { continue }
            ways[game] = state.ladder[state.index]
        }
        return ways
    }

    /// Choosing a layer by hand starts over: the player wants to try for themselves.
    static func reset(_ game: GameID) {
        LadderGrowth.forget(game)
        UserDefaults.standard.removeObject(forKey: quitKey(game))
        UserDefaults.standard.removeObject(forKey: notStartingKey(game))
        UserDefaults.standard.removeObject(forKey: questionKey(game))
        UserDefaults.standard.removeObject(forKey: leftKey(game))
        UserDefaults.standard.removeObject(forKey: pictureKey(game))
        UserDefaults.standard.removeObject(forKey: stillKey(game))
        UserDefaults.standard.removeObject(forKey: key(game))
        UserDefaults.standard.removeObject(forKey: "health.dxmtFailed.\(game.key)")
    }

    /// Quit Game in the overlay: that end is the player's, whatever its timing or exit code – never
    /// a start that didn't take, here or in Steam's log later (`review`). Sonic Mania, quit so on
    /// 1.11., counted as one, and its next start would have gone another way.
    static func playerQuit(_ game: GameID, at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: quitKey(game))
    }

    /// Whether the player quit the game in the overlay since `start`.
    static func quitByPlayer(_ game: GameID, since start: Date) -> Bool {
        quitDate(game).map { $0 >= start } ?? false
    }

    /// When the player last ended it through Nightforge.
    static func quitDate(_ game: GameID) -> Date? { UserDefaults.standard.object(forKey: quitKey(game)) as? Date }

    private static func quitKey(_ game: GameID) -> String { "launchHealth.playerQuit.\(game.key)" }

    /// The player's answer to the curtain's "isn't starting?" (OverlayStep.notStarting) was Quit Game: that start came to
    /// no picture in a minute or more, and the one who waited for it says so.
    static func saidNotStarting(_ game: GameID, at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: notStartingKey(game))
    }

    static func saidNotStarting(_ game: GameID, since start: Date) -> Bool {
        guard let said = UserDefaults.standard.object(forKey: notStartingKey(game)) as? Date else { return false }
        return said >= start
    }

    private static func notStartingKey(_ game: GameID) -> String { "launchHealth.notStarting.\(game.key)" }

    /// The game ended right at a question of its own, answered by the player (the curtain saw it,
    /// LibraryModel.endedAtOwnQuestion): Unity's configuration window closed with Quit – The Forest
    /// on 3.11. went on to its next way for it. The player's choice like Quit Game: no other way,
    /// the way keeps its standing – unless the start's log says the graphics failed or it crashed.
    static func endedAtOwnQuestion(_ game: GameID, at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: questionKey(game))
    }

    /// When the game last ended at a question of its own.
    static func ownQuestionEnd(_ game: GameID) -> Date? {
        UserDefaults.standard.object(forKey: questionKey(game)) as? Date
    }

    /// Not the player's after all (LibraryModel.ownQuestionEndStands).
    static func forgetOwnQuestion(_ game: GameID) {
        UserDefaults.standard.removeObject(forKey: questionKey(game))
    }

    /// Whether the game ended at a question of its own since `start`.
    static func endedAtOwnQuestion(_ game: GameID, since start: Date) -> Bool {
        guard let ended = UserDefaults.standard.object(forKey: questionKey(game)) as? Date else { return false }
        return ended >= start
    }

    /// The player chose "Back to Nightforge" on the curtain: Nightforge stopped watching that start (22.12.2026, REANIMAL: the way
    /// was struck from Steam's log although the crash lay in the publisher's network part). The start is judged neither
    /// as a success nor as a failure, whatever Steam's log says later.
    static func leftForNightforge(_ game: GameID, at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: leftKey(game))
    }

    /// Whether the player went back to Nightforge from the start of `start` on.
    static func leftForNightforge(_ game: GameID, since start: Date) -> Bool {
        guard let left = UserDefaults.standard.object(forKey: leftKey(game)) as? Date else { return false }
        return left >= start
    }

    private static func leftKey(_ game: GameID) -> String { "launchHealth.leftForNightforge.\(game.key)" }

    private static func questionKey(_ game: GameID) -> String { "launchHealth.ownQuestion.\(game.key)" }

    /// Whether an end at a window of the game's own was the player's choice, by what the start left – on top
    /// of what the start flow asks already (LibraryModel.ownQuestionEndStands: no graphics error, no crash,
    /// nothing running after it). Alan Wake, 14.11.2026: its error box ("could not initialize your 3D graphics
    /// card", OK) stood under the curtain as a question, the player pressed OK, and the curtain's watch wrote
    /// "answered by the player: no other way" – the start took it for a failure only because DXVK's own words
    /// stood against it. Metal Gear Solid V's "Failed to load SteamAPI" on 11.11. had nothing else against it
    /// and went into the record as "closed at a question of its own".
    /// `explained`: the table saw the start fail (StartDiagnosis.sawFailure) – then it failed, whatever the
    /// player pressed. `endedAtBox`: the text of the message box the game ended at
    /// (CloserLook.Reading.endedAtBox), which every start's channels print since step E5; a notice leaves
    /// nothing to choose (CloserLook.box). Without one the window wasn't one of Windows' message boxes, and its
    /// words and buttons can't be read from outside: `knownWindow` says the game shows a window of its own
    /// before it plays (`showsOwnWindow`: Unity's configuration window, its own launcher window, another
    /// store's launcher) – an end there stays the player's, as with The Forest's Quit on 3.11. Any other window
    /// before a picture is taken for the game's word that it won't go on: Metal Gear Solid V's "Failed to load
    /// SteamAPI" on 15.11.2026 was a window of its own, no message box (no msgbox line with every start carrying
    /// the channel), and went down as the player's choice where the start had failed. The start flow asks this
    /// since step E5 (LibraryModel.launch, docs/ENTWURF-STARTREZEPT.md 3.3).
    /// `unreadableBefore`, `somethingFound`: such a window can be the game's word that it won't go on, or a small
    /// window of its own that nothing tells of – a language picker, a settings dialog, an older game's launcher –
    /// which the player closed on purpose; from outside the two look alike. The first such end in a Play is taken
    /// for a failed start, as since step E5. The second in the same Play (`unreadableBefore` > 0), with nothing
    /// found that speaks of a failure (`somethingFound`, StartDiagnosis.speaksAgainstAChoice), is the player's:
    /// the same window twice and still no reason is more likely a window closed twice than a failure with no
    /// trace. Up to 17.11.2026 a game closed that way came back once per way of its ladder, with a closer look in
    /// between. The ladder stays where the first end moved it, so a game that really fails on its first ways gets
    /// to the next one with the next Play.
    static func ownQuestionWasAChoice(explained: Bool, endedAtBox: String?, knownWindow: Bool,
                                      unreadableBefore: Int = 0, somethingFound: Bool = false) -> Bool {
        if explained { return false }
        if let endedAtBox { return CloserLook.box(endedAtBox) == .question }
        if knownWindow { return true }
        return unreadableBefore > 0 && !somethingFound
    }

    /// The window a start ended at says nothing Nightforge can read: the table saw no failure, it was no message
    /// box, and the game isn't known to show a window of its own.
    static func endedAtUnreadableWindow(explained: Bool, endedAtBox: String?, knownWindow: Bool) -> Bool {
        !explained && endedAtBox == nil && !knownWindow
    }

    /// Whether a game shows a window of its own before it plays, one the player may close on purpose: Unity's
    /// configuration window, its own launcher window (GameAnalysis.launcherSwitch), another store's launcher.
    static func showsOwnWindow(_ analysis: GameAnalysis?) -> Bool {
        guard let analysis else { return false }
        return analysis.engine == .unity || analysis.launcherSwitch != nil || analysis.launcher != nil
    }

    /// The curtain sank for the game: its window in picture size had the front. Kept like Quit
    /// Game, so a start that ends soon after still counts as one that showed a picture – in the
    /// start flow (`earlyEnd`) and in Steam's log later (`review`), also when a new start called
    /// the watch off.
    static func pictureShown(_ game: GameID, at date: Date = Date()) {
        UserDefaults.standard.set(date, forKey: pictureKey(game))
        GameResolution.screenSeen(game)
    }

    /// Whether the curtain sank for the game since `start`.
    static func showedPicture(_ game: GameID, since start: Date) -> Bool {
        pictureDate(game, since: start) != nil
    }

    /// When the curtain last sank for the game since `start`.
    static func pictureDate(_ game: GameID, since start: Date) -> Date? {
        guard let shown = UserDefaults.standard.object(forKey: pictureKey(game)) as? Date, shown >= start else { return nil }
        return shown
    }

    /// How long the start's picture stood: from the curtain sinking for it to `lastSeen`, the last look that
    /// saw the game run. nil without a picture's mark, or when no look saw it.
    static func pictureStood(_ game: GameID, since start: Date, until lastSeen: Date?) -> TimeInterval? {
        guard let shown = pictureDate(game, since: start), let lastSeen else { return nil }
        return max(0, lastSeen.timeIntervalSince(shown))
    }

    private static func pictureKey(_ game: GameID) -> String { "launchHealth.picture.\(game.key)" }

    /// The picture of the start that began at `start` stands still (StillPicture.stands), or moves again. Kept like the
    /// picture's own mark: Nightforge may be gone before the game is, and Steam's log only says how long that ran (`review`).
    static func noteStill(_ game: GameID, _ stands: Bool, since start: Date, at date: Date = Date()) {
        guard stands != stoodStill(game, since: start) else { return }
        if stands { UserDefaults.standard.set(date, forKey: stillKey(game)) } else { UserDefaults.standard.removeObject(forKey: stillKey(game)) }
    }

    /// Whether the picture stood still when the start that began at `start` was last looked at.
    static func stoodStill(_ game: GameID, since start: Date) -> Bool {
        guard let still = UserDefaults.standard.object(forKey: stillKey(game)) as? Date else { return false }
        return still >= start
    }

    private static func stillKey(_ game: GameID) -> String { "launchHealth.still.\(game.key)" }

    /// Looks at how the last unconfirmed start went when Nightforge wasn't there to watch it.
    /// `crashReportSince`: whether the game left a crash report since that start (`GameLog.crashReports`); it
    /// is asked only where a way is about to be confirmed (`mayConfirm`). Nor does a picture that stood still when it was last
    /// looked at confirm one (`stoodStill`), whoever saw the game's end.
    static func review(_ game: GameID, _ attempts: [LaunchAttempt], steamRoot: URL, locked: Bool = false,
                       crashReportSince: (Date) -> Bool = { _ in false }) {
        let state = load(game, attempts)
        guard !state.trusted, let started = state.startedAt else { return }
        // Back to Nightforge from the curtain: Nightforge didn't watch this start, so it doesn't judge the way.
        if leftForNightforge(game, since: started) { return }
        let still = stoodStill(game, since: started)
        // Quit through Nightforge: the player's end, nothing against the way – and with a picture that stood it ran (quitEnd),
        // unless the game crashed meanwhile.
        if quitByPlayer(game, since: started) {
            let showed = showedPicture(game, since: started)
            let quit = quitEnd(showedPicture: showed, pictureFor: pictureStood(game, since: started, until: quitDate(game)),
                               crashReport: showed && crashReportSince(started), standsStill: still,
                               saidNotStarting: saidNotStarting(game, since: started))
            if quit == .crashed || quit == .stoodStill, attempts.indices.contains(state.index) {
                _ = endedBriefly(game, attempts, way: attempts[state.index].id, locked: locked, crashReport: quit == .crashed,
                                 stillPicture: quit == .stoodStill && !state.counts)
            } else if quit == .confirm {
                confirm(game, attempts)
            }
            return
        }
        guard !endedAtOwnQuestion(game, since: started), let appID = game.steamAppID,
              let session = session(appID: appID, since: started, steamRoot: steamRoot)
        else { return }
        let span = session.ended.timeIntervalSince(session.began)
        // Without Nightforge watching, Steam's log only says how long it ran (`drawingWindow`).
        if let shown = pictureDate(game, since: started) {
            if session.ended.timeIntervalSince(shown) < briefPicture, attempts.indices.contains(state.index) {
                _ = endedBriefly(game, attempts, way: attempts[state.index].id, locked: locked)
            } else if span >= drawingWindow, !still {
                if crashReportSince(started), attempts.indices.contains(state.index) {
                    _ = endedBriefly(game, attempts, way: attempts[state.index].id, locked: locked, crashReport: true)
                } else {
                    confirm(game, attempts)
                }
            }
        } else if span < failureWindow {
            advance(game, attempts, locked: locked)
        } else if span >= drawingWindow, !crashReportSince(started) {
            confirm(game, attempts)
        }
    }

    /// What the player should know about the way Nightforge picked, if it isn't the first.
    static func note(_ game: GameID, _ attempts: [LaunchAttempt]) -> String? {
        let (index, _) = current(game, attempts)
        guard index > 0 else { return nil }
        // Which graphics layer that is shows in the game's options; here it's enough to know it was handled.
        return L10n.t("This game didn't start the usual way, so Nightforge now starts it another way, automatically.")
    }

    /// The game's first session after `since`: from the first "Game process added" to the moment the last of
    /// its processes was removed. nil when Steam's log doesn't show a finished session (never started, still
    /// running, or log gone).
    static func session(appID: Int, since: Date, steamRoot: URL) -> (began: Date, ended: Date)? {
        let logs = ["logs/console_log.previous.txt", "logs/console_log.txt"].map { steamRoot.appendingPathComponent($0) }
        let text = logs.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current

        // Launchers end after a few seconds and start the game itself; a process that follows
        // within this gap still belongs to the same session.
        let handOver: TimeInterval = 15
        var first: Date?
        var ended: Date?
        var running = Set<String>()
        for line in text.split(whereSeparator: \.isNewline) where line.hasPrefix("[") {
            let added = line.contains("Game process added : AppID \(appID) ")
            let removed = line.contains("Game process removed: AppID \(appID) ")
            guard added || removed,
                  let close = line.firstIndex(of: "]"),
                  let time = formatter.date(from: String(line[line.index(after: line.startIndex)..<close])),
                  time >= since.addingTimeInterval(-2)
            else { continue }
            let process = line.range(of: "ProcID ").map { String(line[$0.upperBound...].prefix { $0.isNumber }) } ?? ""
            if added {
                if let ended, time.timeIntervalSince(ended) > handOver { break }  // a later session
                first = first ?? time
                ended = nil
                running.insert(process)
            } else if first != nil {
                running.remove(process)
                if running.isEmpty { ended = time }
            }
        }
        guard let first, let ended, running.isEmpty else { return nil }
        return (first, ended)
    }
}

/// What Nightforge found out about a game by itself, beyond the profile list: runtimes its
/// programs turned out to need, and where its last start begins in GameLog.
enum LearnedFixes {
    private static func winetricksKey(_ game: GameID) -> String { "learned.winetricks.\(game.key)" }
    private static func markKey(_ game: GameID) -> String { "learned.logMark.\(game.key)" }

    static func winetricks(_ game: GameID) -> [String] {
        UserDefaults.standard.stringArray(forKey: winetricksKey(game)) ?? []
    }

    static func addWinetricks(_ verbs: [String], for game: GameID) {
        let known = winetricks(game)
        UserDefaults.standard.set(known + verbs.filter { !known.contains($0) }, forKey: winetricksKey(game))
    }

    private static func noAVXKey(_ game: GameID) -> String { "learned.noAVX.\(game.key)" }

    /// The game crashed on an instruction Rosetta can't run while AVX was advertised: it starts
    /// without the hint from now on.
    static func noAVX(_ game: GameID) -> Bool { UserDefaults.standard.bool(forKey: noAVXKey(game)) }

    static func setNoAVX(_ game: GameID) { UserDefaults.standard.set(true, forKey: noAVXKey(game)) }

    /// Whether Rosetta advertises AVX to this game.
    static func avx(_ game: GameID, profile: GameProfile?) -> Bool {
        profile?.avx != false && !noAVX(game)
    }

    private static func dllsOffKey(_ game: GameID) -> String { "learned.dllsOff.\(game.key)" }
    private static func stepsKey(_ game: GameID) -> String { "learned.steps.\(game.key)" }

    /// All the diagnosis has taught about the game so far, as the part of its recipe it is
    /// (StartRecipe.Learned): the runtimes and the AVX hint under the keys they have had since 0.2, and from
    /// step E on the DLLs kept unloaded and which rule asked for what.
    static func learned(_ game: GameID, defaults: UserDefaults = .standard) -> StartRecipe.Learned {
        StartRecipe.Learned(dllsOff: defaults.stringArray(forKey: dllsOffKey(game)) ?? [],
                            runtimes: defaults.stringArray(forKey: winetricksKey(game)) ?? [],
                            noAVX: defaults.bool(forKey: noAVXKey(game)),
                            steps: defaults.stringArray(forKey: stepsKey(game)) ?? [])
    }

    /// Keeps it, under the same keys: `winetricks` and `noAVX` answer what was learned through the table too.
    static func keep(_ learned: StartRecipe.Learned, for game: GameID, defaults: UserDefaults = .standard) {
        func set(_ list: [String], _ key: String) {
            if list.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(list, forKey: key) }
        }
        set(learned.dllsOff, dllsOffKey(game))
        set(learned.runtimes, winetricksKey(game))
        set(learned.steps, stepsKey(game))
        if learned.noAVX { defaults.set(true, forKey: noAVXKey(game)) } else { defaults.removeObject(forKey: noAVXKey(game)) }
    }

    /// Forgets all the diagnosis taught about the game (`learned`) and says what went. For a start over "as if
    /// the game were new" (LibraryModel.startOver, startMostCompatible): what was learned was kept for good up to
    /// 15.11.2026 – a remedy that didn't help, or one that cost the game something (NVIDIA's interface off takes
    /// DLSS along), had no button that took it back. What a game still needs is learned again at the first
    /// start that fails for it: a start over's ways are watched, every one. Not where a layer is chosen by hand
    /// (LaunchHealth.reset alone): a start on a way that ran well before isn't watched, and a remedy the game
    /// needs wouldn't come back. Where its last start begins in the log stays.
    @discardableResult
    static func forget(_ game: GameID, defaults: UserDefaults = .standard) -> StartRecipe.Learned {
        let had = learned(game, defaults: defaults)
        keep(StartRecipe.Learned(), for: game, defaults: defaults)
        return had
    }

    static func setLastLaunch(_ game: GameID, logMark: UInt64) {
        UserDefaults.standard.set(String(logMark), forKey: markKey(game))
    }

    static func lastLaunchMark(_ game: GameID) -> UInt64? {
        UserDefaults.standard.string(forKey: markKey(game)).flatMap(UInt64.init)
    }
}

/// The first-seconds watch of a start, a look a second (LibraryModel.survivesFirstSeconds). A launcher
/// handing over to the game leaves a gap of a few seconds, so only a longer absence counts as the game
/// having ended – and only one seen in a list asked for just now. A look without an answer (no list, or
/// an old one from before the start that doesn't know the game: GameProcesses.Presence) counts for
/// neither side; a watch that gets none for long says `unknown`, which learns nothing – not that the
/// game ended, which would start it again another way, nor that it survived. Steam's setup in the game's
/// folder (SteamSetup) is neither: the game waits for it, and its time isn't the game's – the failure
/// window counts without it, up to `SteamSetup.patience`.
struct FirstSecondsWatch {
    enum Verdict: Equatable { case survived, ended, unknown }

    /// Looks in a row at an absent game that end the watch.
    static let goneLooks = 10
    /// Looks in a row without an answer that end the watch as unknown.
    static let silentLooks = 30

    private var absent = 0
    private var silent = 0
    private var sawRunning = false
    /// Looks at Steam's setup with no process of the game's (a look a second).
    private var setupLooks = 0

    /// Looks in a row at an absent game so far.
    var absentLooks: Int { absent }

    /// Whether the watch goes on `elapsed` seconds in: for the failure window – without the setup's time – and beyond it
    /// for an absence that has begun and isn't over yet.
    func continues(after elapsed: TimeInterval) -> Bool {
        let setup = min(TimeInterval(setupLooks), SteamSetup.patience)
        return elapsed - setup < LaunchHealth.failureWindow || (absent > 0 && absent < Self.goneLooks)
    }

    /// Takes a look; the verdict when it settles the watch.
    mutating func look(_ presence: GameProcesses.Presence) -> Verdict? {
        switch presence {
        case .running:
            absent = 0
            silent = 0
            sawRunning = true
        case .settingUp:
            absent = 0
            silent = 0
            setupLooks += 1
        case .gone:
            absent += 1
            silent = 0
        case .unknown:
            silent += 1
        }
        if absent >= Self.goneLooks { return .ended }
        if silent >= Self.silentLooks { return .unknown }
        return nil
    }

    /// What the watch says when its time is up: survived if the game was seen running and wasn't seen gone since.
    var verdictAtEnd: Verdict { sawRunning && absent == 0 ? .survived : .unknown }
}

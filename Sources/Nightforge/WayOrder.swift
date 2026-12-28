import Foundation

/// The order in which what Nightforge knows picks a game's first way (docs/ENTWURF-SMARTER-START.md 1), strongest first:
/// a profile tested on a Mac, the way this Mac confirmed for the game, a profile from elsewhere (those three in
/// `LaunchHealth.attempts(for:…game:…)`), then – decided here, from nothing but what is at hand before the first start –
/// a way rule over the game's files (WayRules), a report where the files show nothing (R5), a finding of the files
/// themselves, and what games of the same sort proved on this Mac (R6, `sorted`). A way a report names that the ladder
/// lacks goes at its end (`withReports`, below). Nothing starts a game for it.
extension LaunchHealth {
    /// What put a ladder's first way first.
    enum FirstFrom: Equatable {
        case profile
        /// A way rule, by its id.
        case rule(String)
        /// Highball, PCGamingWiki's DirectX 12 or AppleGamingWiki (`hinted`).
        case report
        /// The files themselves: DirectX 12 and no switch known to hold the game to 11 (`fromFiles`).
        case files
        /// Nothing in particular: the usual ways for what the files show, or for files that show nothing.
        case usual
    }

    struct Decided: Equatable {
        var attempts: [LaunchAttempt]
        var from: FirstFrom
        /// The layer a report put first, nil where none did: "Most compatible" starts with it (`ladder`), the game's page
        /// names it.
        var report: GraphicsLayer?
        /// Decided in the order of 0.4 (way rules given); false: as up to 0.3.8.
        var byRules: Bool

        var rule: String? {
            if case .rule(let id) = from { return id }
            return nil
        }

        /// Whether the first way stays first whatever games of its sort proved: where a rule, a report or the files put it
        /// there. What a sort proved orders the ways; it doesn't choose against those (R6).
        var keepsFirst: Bool {
            guard byRules else { return false }
            switch from {
            case .rule, .report, .files: return true
            case .profile, .usual: return false
            }
        }
    }

    /// A game's ways from what is at hand before its first start, without what it learned itself (that's
    /// `attempts(for:…game:…)`). `rules` nil: as up to 0.3.8 – a report before the files wherever it fits, no way rules.
    /// With rules (an empty set too): a profile's layer, else the first way rule that holds for the files, else a report
    /// where the files show no interface at all (R5: measured, the reports cost as many first starts as they saved where the
    /// files named one – Dead Island 2, Control, GTFO, 13.12.2026), else the files' own finding.
    static func decide(for analysis: GameAnalysis, profile: GameProfile?, hint: SourceHint?, rules: WayRules?, facts: GameFacts,
                       d3dMetal: Bool, vulkanLayer: Bool, kosmicKrisp: Bool, filesDecide: Bool) -> Decided {
        let own = profile?.graphics
        let rule = own == nil && filesDecide ? rules?.match(analysis, facts: facts, d3dMetal: d3dMetal) : nil
        let report = own == nil && rule?.first == nil && (rules == nil || analysis.apis.isEmpty)
            ? hinted(hint, analysis: analysis, d3dMetal: d3dMetal) : nil
        let files = filesDecide ? fromFiles(analysis, d3dMetal: d3dMetal) : nil
        let preferred = own ?? rule?.first ?? report ?? files
        var list = ways(analysis, first: preferred, profile: profile, d3dMetal: d3dMetal, vulkanLayer: vulkanLayer,
                        kosmicKrisp: kosmicKrisp, filesDecide: filesDecide)
        for layer in rule?.add ?? [] where (layer != .d3dmetal || d3dMetal) && !list.contains(where: { $0.graphics == layer }) {
            list.append(LaunchAttempt(graphics: layer))
        }
        // Where the files' interfaces leave no choice (DirectX 9 alone, DirectX 12 alone, Vulkan), what was preferred didn't lead.
        let led = preferred != nil && list.first?.graphics == preferred
        let from: FirstFrom
        if own != nil {
            from = .profile
        } else if let rule, rule.first != nil, led {
            from = .rule(rule.id)
        } else if report != nil, led {
            from = .report
        } else if files != nil, led, !analysis.apis.isEmpty {
            from = .files
        } else {
            from = .usual
        }
        return Decided(attempts: list, from: from, report: from == .report ? report : nil, byRules: rules != nil)
    }

    /// The ways by what games of the same sort proved on this Mac (`ordered`, StartEvidence.sortScores): all of them where
    /// the first way is only the usual one, the ways behind it where a rule, a report or the files put it first
    /// (`Decided.keepsFirst`).
    static func sorted(_ attempts: [LaunchAttempt], keepingFirst: Bool, bySort points: [String: Int]) -> [LaunchAttempt] {
        guard keepingFirst, let first = attempts.first else { return ordered(attempts, bySort: points) }
        return [first] + ordered(Array(attempts.dropFirst()), bySort: points)
    }
}

// MARK: - Ways from Mac reports on the ladder (docs/ENTWURF-SMARTER-START.md 3.2)

/// A way a Mac report names (Highball, PCGamingWiki's DirectX 12 alone, AppleGamingWiki) goes on a game's ladder where the
/// ladder lacks it: at its end, behind every way the files, the rules and the diagnosis gave, in whatever order games of its
/// sort put those (`startWays`: the sort never moves it up). Never first – R5 keeps the reports
/// from choosing where the files show an interface – and never before a way of the files: measured on 14.12.2026
/// (tests/StartGuessTest), a report alone picks the documented first way for 8 of the 16 games it names, the app's ladder for
/// 15 of them, and where the first way missed (REANIMAL, The Forest) the files' second way was the documented one both times,
/// a report's way neither time. At the end the ladder only grows, so what a game saved on it holds (`saved`: the same ways with
/// more at the end): its confirmed way and how far a run got. Not for a game whose way never changes by itself (an anti-cheat:
/// no rules for it), not where a profile names a layer.
extension LaunchHealth {
    struct ReportedWay: Equatable {
        var attempt: LaunchAttempt
        /// SourceHint.source of the first report naming it; nil: no report names it now, it stays from an earlier one
        /// because the game was started on a ladder with it (`held`).
        var source: String?
    }

    /// Whether a report's layer can draw what the files show, as a later way. D3DMetal: Direct3D 10 to 12, where the engine
    /// carries it. DXMT and DXVK: Direct3D 10 and 11. Files that show nothing take any of them. Never for Direct3D 9 alone:
    /// under winecx DXMT and D3DMetal leave Direct3D 9 to DXVK's (Engine.layerOverrides), which gets no device without the
    /// Vulkan layer or KosmicKrisp, and where it gets one DXVK is on the ladder already – Highball's DXMT for Left 4 Dead 2
    /// and Dishonored means WineD3D's Direct3D 9 there. WineD3D and Automatic never: no report picks them (`hinted`), and
    /// "Most compatible" would start the game on WineD3D for a report.
    static func reportFits(_ layer: GraphicsLayer, _ analysis: GameAnalysis, d3dMetal: Bool) -> Bool {
        switch layer {
        case .d3dmetal: return d3dMetal && (analysis.usesD3D11 || analysis.apis.contains(.d3d12) || analysis.apis.isEmpty)
        case .dxmt, .dxvk: return analysis.usesD3D11 || analysis.apis.isEmpty
        case .wined3d, .automatic: return false
        }
    }

    /// The ways the reports name that `attempts` lacks, each layer once, in the reports' order, where it fits
    /// (`reportFits`). DXMT and DXVK with the engine's DirectX 11 switch, as the ladder has them; D3DMetal without one.
    static func reportedWays(_ reports: [SourceHint], missingFrom attempts: [LaunchAttempt], analysis: GameAnalysis,
                             d3dMetal: Bool) -> [ReportedWay] {
        var added: [ReportedWay] = []
        for report in reports where reportFits(report.graphics, analysis, d3dMetal: d3dMetal) {
            let layer = report.graphics
            guard !attempts.contains(where: { $0.graphics == layer }), !added.contains(where: { $0.attempt.graphics == layer }) else { continue }
            let arguments = layer == .d3dmetal ? [] : analysis.preferD3D11Arguments
            added.append(ReportedWay(attempt: LaunchAttempt(graphics: layer, arguments: arguments), source: report.source))
        }
        return added
    }

    /// The ways a game's saved ladder (`savedLadder`) has beyond all of `attempts`, where a report may have put them and they
    /// still fit: they stay when no report names them any more. Without them the ladder would have lost ways, and the game
    /// would start over – off the way it proved on this Mac. All of them or none: a part would start it over all the same.
    /// In the saved ladder's order; the order it had stays (`startWays`: a game keeps the order it started on).
    static func held(_ saved: [String]?, beyond attempts: [LaunchAttempt], analysis: GameAnalysis, d3dMetal: Bool) -> [LaunchAttempt] {
        let ids = attempts.map(\.id)
        guard let saved, saved.count > ids.count, Set(ids).isSubset(of: saved) else { return [] }
        var extra: [LaunchAttempt] = []
        for id in saved where !ids.contains(id) {
            let parts = id.split(separator: " ").map(String.init)
            guard let layer = parts.first.flatMap(GraphicsLayer.init(rawValue:)), reportFits(layer, analysis, d3dMetal: d3dMetal),
                  !(attempts + extra).contains(where: { $0.graphics == layer })
            else { return [] }
            extra.append(LaunchAttempt(graphics: layer, arguments: Array(parts.dropFirst())))
        }
        return extra
    }

    /// `attempts` with the ways from reports at its end: first those the game's saved ladder holds (`held`), then those the
    /// reports name now that it still lacks (`reportedWays`). `added`: both, a held one with the report that names it now, if any.
    static func withReports(_ attempts: [LaunchAttempt], reports: [SourceHint], saved: [String]? = nil, analysis: GameAnalysis,
                            d3dMetal: Bool) -> (attempts: [LaunchAttempt], added: [ReportedWay]) {
        let kept = held(saved, beyond: attempts, analysis: analysis, d3dMetal: d3dMetal)
        let named = reportedWays(reports, missingFrom: attempts, analysis: analysis, d3dMetal: d3dMetal)
        var added = kept.map { way in ReportedWay(attempt: way, source: named.first { $0.attempt.graphics == way.graphics }?.source) }
        added += reportedWays(reports, missingFrom: attempts + kept, analysis: analysis, d3dMetal: d3dMetal)
        return (attempts + added.map(\.attempt), added)
    }

    /// The line for the log, beside the start plan.
    static func reportedLine(_ game: String, _ way: ReportedWay) -> String {
        "\(game): \(way.attempt.id) on its ladder as a later way, "
            + (way.source.map { "added: \(SourceHint.name(of: $0)) names it" } ?? "kept: a report named it when the game started on it")
    }
}

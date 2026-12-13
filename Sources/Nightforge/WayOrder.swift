import Foundation

/// The order in which what Nightforge knows picks a game's first way (docs/ENTWURF-SMARTER-START.md 1), strongest first:
/// a profile tested on a Mac, the way this Mac confirmed for the game, a profile from elsewhere (those three in
/// `LaunchHealth.attempts(for:…game:…)`), then – decided here, from nothing but what is at hand before the first start –
/// a way rule over the game's files (WayRules), a report where the files show nothing (R5), a finding of the files
/// themselves, and what games of the same sort proved on this Mac (R6, `sorted`). Nothing starts a game for it.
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

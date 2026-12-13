import Foundation

/// What a game with an anti-cheat gets from the way logic (docs/ENTWURF-SMARTER-START.md 3.6): one way, and the player
/// knows it. The way never changes by itself there (NextStart.handsOff, LaunchHealth.advance `locked`) – another graphics
/// layer under it may look like tampering, and the account is at stake – and Nightforge loads nothing into the game's
/// process. A profile's way (tested on a Mac) always goes first (WayOrder.decide: `own`); where there is none, the first
/// way comes from the files and counts for the only one, so the page says so before the first start, and the curtain says
/// why no second try follows when it fails. Pure functions.
enum AntiCheatWay {
    /// Whether only one way is tried: the game's way is locked, no profile names the layer, and it hasn't started yet
    /// with a way Nightforge could keep (`launch`: LaunchHealth.peek – a way tried before has its place already).
    static func oneWayOnly(locked: Bool, profileWay: GraphicsLayer?, started: Bool) -> Bool {
        locked && profileWay == nil && !started
    }

    /// Whether a game's way is locked by what is read already: its profile's anti-cheat or own protection, a block, the
    /// anti-cheat its files showed (the same look as `WayRules.locked`, here for a game whose files weren't read yet).
    static func locked(profile: GameProfile?, blocked: Bool, filesAntiCheat: [String]) -> Bool {
        profile?.ownAntiCheat == true || profile?.antiCheat != nil || profile?.antiCheatOnline != nil || blocked
            || !filesAntiCheat.isEmpty
    }

    /// The page's one calm sentence before the first start.
    static var pageSentence: String { L10n.t("Nightforge tries only one way here.") }

    /// `rated` with the sentence added to its note – not where the game is stopped anyway (the block says why).
    static func addingSentence(to rated: Compatibility, oneWay: Bool) -> Compatibility {
        guard oneWay, !rated.level.stopsGame else { return rated }
        var result = rated
        result.note = [rated.note, pageSentence].compactMap { $0 }.joined(separator: " ")
        return result
    }

    // MARK: - What the files say, after the lists (docs/ENTWURF-SMARTER-START.md, package 4b)

    /// Whether the lists know how the game's anti-cheat goes on a Mac, so that its files don't block it: a block of theirs
    /// (`listBlock`, not one from the files), a profile's word on anti-cheat (an empty list too: "it runs after all"), its
    /// own protection or "not yet", or AreWeAntiCheatYet listing the game at all (`listed`, the profile list's index) – a game
    /// it has as running has no profile. A list from before that index (`listed` nil) can't say, so the files block nothing.
    static func listsKnow(listBlock: AntiCheatBlock?, profile: GameProfile?, listed: Bool?) -> Bool {
        listBlock != nil || profile?.antiCheat != nil || profile?.antiCheatOnline != nil || profile?.ownAntiCheat == true
            || profile?.notYet != nil || listed != false
    }

    /// The block a game's own files call for (GameAnalysis.antiCheat, AntiCheatEffect), as the lists' blocks are: a full one
    /// for a system that stops it, one for Easy Anti-Cheat or BattlEye only when Steam lists no single player for it. None
    /// where the lists know the game, or where Steam offers to start it without its anti-cheat (LibraryScanner.markAntiCheat).
    static func fileBlock(antiCheat: [String], listsKnow: Bool, onlineOnlyGame: Bool, startsWithout: Bool) -> AntiCheatBlock? {
        guard !listsKnow, !startsWithout, !antiCheat.isEmpty else { return nil }
        let effects = antiCheat.map(AntiCheatSystem.effect(ofName:))
        if effects.contains(.stops) {
            return AntiCheatBlock(antiCheat: antiCheat, geforceNow: nil, fromFiles: true)
        }
        if onlineOnlyGame, effects.contains(.stopsOnlineOnlyGames) {
            return AntiCheatBlock(antiCheat: antiCheat, geforceNow: nil, onlineOnly: true, fromFiles: true)
        }
        return nil
    }
}

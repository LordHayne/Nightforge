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
}

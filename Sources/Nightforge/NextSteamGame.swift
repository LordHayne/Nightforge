import Foundation

/// Whose settings a Steam takes that Nightforge starts in the background – at its own start, or when Steam wakes after its
/// sleep (SteamOnDemand) – in console mode (docs/ENTWURF-SPIELWECHSEL.md, Weg 2; Thomas' order of 23.11.2026). Up to now it
/// took the settings of the game started last (F5, Engine.rememberedLaunch); a different game then cost a Steam restart at its
/// Play, 20–23 s on 23.11. In console mode the game most likely next is the one Home puts first under "Continue playing": its
/// settings are known from its last start (Engine.rememberLaunch), so Steam starts with them.
///
/// Only a guess about Steam's environment and its Wine session: nothing starts, nothing is asked, and a guess that's wrong costs
/// the restart there would have been anyway.
enum NextSteamGame {
    /// One game on Home's rail: its key (GameID.key), and whether it starts through Nightforge's Windows Steam, whose settings
    /// this is about.
    struct Entry: Equatable {
        let key: String
        let windowsSteam: Bool
    }

    /// The games under "Continue playing", front first, that start through the Windows Steam. `rail`: Home's games in their
    /// order; `startersFrom`: where "To start with" begins in it (nil: the whole rail continues).
    static func continuing(rail: [Entry], startersFrom: Int?) -> [String] {
        rail.prefix(min(startersFrom ?? rail.count, rail.count)).filter(\.windowsSteam).map(\.key)
    }

    /// The game whose settings a background Steam takes: in console mode the first of `continuing` whose settings are known
    /// (`remembered`). Nil outside console mode, or with none known: the game started last, as before.
    static func pick(consoleMode: Bool, continuing: [String], remembered: (String) -> Bool) -> String? {
        guard consoleMode else { return nil }
        return continuing.first(where: remembered)
    }

    /// Whether the guess may change Steam's settings now: only for a Steam that isn't running (its settings are what it
    /// started with) and with no Windows game known to run (Retina or msync changing would end the session under it). An
    /// unknown process list (nil) says nothing, so nothing changes.
    static func mayTake(steamRunning: Bool?, windowsGameRunning: Bool?) -> Bool {
        steamRunning == false && windowsGameRunning == false
    }
}

import Foundation

/// A game's own variables, where Steam starts it (wrapper/game-start.c). Steam hands its whole environment to every game and
/// reads some of the same names for itself – with "SteamDeck" it would become the Steam Deck's client – so what one game is
/// to see goes past Steam: its LaunchOptions start this program, which sets the variables and starts Steam's own command
/// line for the game (SteamProgram). It waits for the game, so Steam counts and syncs as without it.
enum GameStarter {
    nonisolated(unsafe) static var program: URL? = Bundle.main.url(forResource: "game-start", withExtension: "exe")

    /// Where the Windows environment has it: a place that stays the same, wherever Nightforge itself lies, as the game's
    /// LaunchOptions name it.
    static var place: URL { Engine.prefix.appendingPathComponent("drive_c/Program Files/Nightforge/game-start.exe") }

    /// Puts the program there, or a newer build of it. False when it can't be: a build without it, a full disk.
    static func install(_ program: URL? = program, at place: URL = place) -> Bool {
        let fm = FileManager.default
        guard let program else { return false }
        if fm.contentsEqual(atPath: program.path, andPath: place.path) { return true }
        let fresh = place.appendingPathExtension("new")
        do {
            try fm.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.removeItem(at: fresh)
            try fm.copyItem(at: program, to: fresh)
            guard rename(fresh.path, place.path) == 0 else { throw POSIXError(.EIO) }
            return true
        } catch {
            try? fm.removeItem(at: fresh)
            return false
        }
    }

    /// What stands before Steam's command in the game's LaunchOptions: "\"C:\…\game-start.exe\" SteamDeck=1 -- ".
    /// Plain values only, with nothing in them Steam or Windows would take apart.
    static func words(_ variables: [String: String], at place: URL = place) -> String? {
        let plain = #/[A-Za-z0-9._-]+/#
        guard !variables.isEmpty, variables.allSatisfy({ $0.key.wholeMatch(of: plain) != nil && $0.value.wholeMatch(of: plain) != nil })
        else { return nil }
        let said = variables.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        return "\"" + Engine.windowsPath(of: place) + "\" " + said + " -- "
    }

    /// Whether a process is this program: it names the game's program in its command line and lies in the game's folder with
    /// its working folder, and is neither the game nor its picture (GameProcesses.runsFrom).
    static func isStarter(command: String) -> Bool { command.lowercased().contains(#"\nightforge\game-start.exe"#) }
}

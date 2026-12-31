import Foundation

/// Steam's browser processes (steamwebhelper under Wine, "Steam Helper" for Steam for Mac) keep
/// running behind every game, and run from the game bundle they even share its Game Mode priority.
/// While a game runs they go into macOS's background state – efficiency cores, throttled disk – so
/// the game has the performance cores to itself. Only the browser: Steam's main process talks to
/// the game and starts it, and a process it started would inherit the background state.
enum SteamPriority {
    private static let windowsHelpers = ["steamwebhelper"]
    private static let macHelpers = ["/Steam.AppBundle/Steam/Contents/Frameworks/Steam Helper.app/"]

    /// Always both lists: a second script takes over from the first without putting anything back, so a browser the
    /// first one put down (a Mac "Steam Helper" beside an Epic game) would stay down under a game that names only the
    /// other list. A helper that doesn't run is simply not found.
    private static let both = windowsHelpers + macHelpers

    static var windowsHelpersForTest: [String] { windowsHelpers }
    static var macHelpersForTest: [String] { macHelpers }

    /// What to watch: the text a game's processes carry in `ps` and Steam's browsers to put back and forth.
    struct Plan: Equatable {
        let pattern: String
        let helpers: [String]
        /// `pattern` for the script: a line for each way to write it.
        var lines: String { ProcessList.spellings(pattern).joined(separator: "\n") }
    }

    /// The decision, free of processes. `viaSteam`: Steam started the game (as always before; its browsers are
    /// running, and the game's start decided which of the two Steams). Any other start (Epic, GOG, Battle.net) puts
    /// Steam's browser back only where one runs: nothing starts Steam under a game (SteamOnDemand wakes it only
    /// when no game is busy), so a script beside a game with no Steam would only call `ps` every 10 s for nothing.
    /// Both Steams count there, the Windows one under Wine and Steam for Mac. Never for a game in the player's own
    /// bottle (CrossOver). Only the browser's priority changes, never the game's: an anti-cheat sees no difference.
    static func plan(_ game: Game, viaSteam: Bool, windowsSteamRunning: Bool, macSteamRunning: Bool) -> Plan? {
        if game.platform == .mac {
            let folder = game.installDir.path
            guard folder.count > 1 else { return nil }
            if viaSteam { return Plan(pattern: folder + "/", helpers: both) }
            guard windowsSteamRunning || macSteamRunning else { return nil }
            return Plan(pattern: folder + "/", helpers: both)
        }
        guard game.bottle.isBuiltIn, !game.installDirName.isEmpty else { return nil }
        if viaSteam { return Plan(pattern: "\\steamapps\\common\\\(game.installDirName)\\", helpers: both) }
        guard game.provider != .steam, windowsSteamRunning || macSteamRunning else { return nil }
        return Plan(pattern: game.windowsFolderMarker, helpers: both)
    }

    /// After a start through Steam.
    static func watch(_ game: Game) {
        if let plan = plan(game, viaSteam: true, windowsSteamRunning: true, macSteamRunning: true) { watch(plan) }
    }

    /// After the start of an Epic, GOG or Battle.net game.
    static func watchBesideStore(_ game: Game) async {
        let windows = await Engine.offMain { Engine.isSteamRunning }
        if let plan = plan(game, viaSteam: false, windowsSteamRunning: windows, macSteamRunning: MacSteam.isRunning) { watch(plan) }
    }

    /// Follows the running game in a small detached script (Nightforge usually quits right after a
    /// launch), which puts Steam's browser back once the game has ended.
    static func watch(_ plan: Plan) {
        let script = Engine.supportDir.appendingPathComponent("steam-priority.sh")
        let text = scriptText
        guard (try? text.write(to: script, atomically: true, encoding: .utf8)) != nil else { return }
        let process = DetachedProcess()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path, Engine.supportDir.appendingPathComponent("steam-priority.pid").path, plan.lines] + plan.helpers
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()  // keeps running after Nightforge has quit
    }

    static let scriptText = #"""
        #!/bin/bash
        # Written by Nightforge when a game starts: while it runs, Steam's browser processes wait on
        # the efficiency cores. Ends with the game and puts them back.
        # GAME: a line for each way to write it (ProcessList.spellings); grep -F takes any of them.
        PIDFILE="$1"; GAME="$2"; shift 2
        # Names as they are, not "M-CM-<" for "ü".
        list() { LC_ALL= LC_CTYPE=UTF-8 ps -axo pid=,pri=,command=; }
        HELPERS=(); for helper in "$@"; do HELPERS+=(-e "$helper"); done
        # One at a time: this game takes over from one that has just ended. Only if that PID still is
        # this script: after a restart or a crash it can belong to anything.
        OLD="$(cat "$PIDFILE" 2>/dev/null)"
        [ -n "$OLD" ] && ps -p "$OLD" -o command= 2>/dev/null | grep -qF steam-priority.sh && kill "$OLD" 2>/dev/null
        echo $$ > "$PIDFILE"
        # -F: Windows paths are full of backslashes; game processes live under steamapps and never count as Steam.
        # Not this script either: its own command line carries the helper names as arguments.
        helpers() { printf '%s\n' "$1" | grep -iF "${HELPERS[@]}" | grep -viF -e steamapps -e "$0"; }
        # A Windows game a launcher started by its bare name shows no folder; Wine gives it the game's
        # as its working folder. Not Windows' or Steam's own programs.
        from_folder() {
          case "$GAME" in /*) return 1;; esac
          local pids
          pids="$(printf '%s\n' "$1" | grep -iF .exe | grep -viF -e 'c:\windows\' -e '\steam\' -e steamwebhelper | awk '{ print $1 }' | paste -sd, -)"
          [ -n "$pids" ] && LC_ALL= LC_CTYPE=UTF-8 lsof -a -d cwd -Fn -p "$pids" 2>/dev/null | sed -n 's|^n\(.*\)$|\1/|p' | grep -qiF -- "${GAME//\\//}"
        }
        absent=0
        while [ $absent -lt 2 ]; do      # a launcher handing over to the game leaves a short gap
          list="$(list)"
          # Not this script, whose own command line names the game's folder too; not legendary or gogdl,
          # which carry a game's folder in an update or a download and are no game.
          if printf '%s\n' "$list" | grep -iF -- "$GAME" | grep -viqF -e crashhandler -e "$0" -e '/legendary ' -e '/gogdl ' || from_folder "$list"; then
            absent=0
            # Priority 4 is the background state; only new helpers need it.
            helpers "$list" | awk '$2 != 4 { print $1 }' | while read -r pid; do taskpolicy -b -p "$pid" 2>/dev/null; done
          else
            absent=$((absent + 1))
          fi
          sleep 10
        done
        helpers "$(list)" | awk '{ print $1 }' | while read -r pid; do taskpolicy -B -p "$pid" 2>/dev/null; done
        [ "$(cat "$PIDFILE" 2>/dev/null)" = "$$" ] && rm -f "$PIDFILE"
        """#
}

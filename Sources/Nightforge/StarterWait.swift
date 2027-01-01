import CoreGraphics
import Foundation

/// Another company's launcher a game hands its start to: Ubisoft Connect, the EA app, Rockstar's and the others the
/// launcher detection knows (GameAnalysis.launcher, FileDetection.launcherName). Their programs live in folders of their
/// own, not in the game's, so they never count as the game – neither as its picture nor as its failure (docs/ENTWURF-
/// SMARTER-START.md, package 7).
///
/// The measure is Far Cry 3 on 13.12.2026: farcry3_d3d11.exe handed over to upc.exe and ended; Nightforge took that for a
/// start that failed, and the "DxvkAdapter: Failed to create device" of UplayWebCore.exe, Ubisoft Connect's Chromium
/// window, sent it on to another way. The game itself was never judged.
enum Starters {
    struct Family: Equatable {
        /// The name GameAnalysis.launcher gives it.
        let name: String
        /// Its programs by file name, lower-cased; only names no game would have.
        let programs: Set<String>
        /// Its folders in a Windows path, lower-cased with backslashes: a program there is the launcher's whatever its name
        /// (Rockstar's is called Launcher.exe).
        let folders: [String]
        /// Its programs that lie in the game's own folder and are the launcher's all the same, lower-cased whole names: the
        /// installer the store brings along, and the redirector it starts in the game's place, which waits there until the
        /// launcher has started the game (docs/ENTWURF-ROCKSTAR-EA.md, with the source of each name).
        var inGameFolder: Set<String> = []
        /// A start reads the process list with this launcher's processes set apart (`apart`): one whose arguments name the
        /// game's folder isn't the game. Only for the launchers looked at for it; the others count as before.
        var standsApart = false
    }

    static let families: [Family] = [
        Family(name: "Ubisoft Connect",
               programs: ["upc.exe", "uplayservice.exe", "uplaywebcore.exe", "ubisoftconnect.exe", "uplay.exe",
                          "ubisoftgamelauncher.exe", "ubisoftgamelauncher64.exe", "uplaycrashreporter.exe"],
               folders: [#"\ubisoft\ubisoft game launcher\"#]),
        Family(name: "EA app",
               programs: ["eadesktop.exe", "eabackgroundservice.exe", "ealocalhostsvc.exe", "ealauncher.exe", "link2ea.exe",
                          "origin.exe", "originwebhelperservice.exe", "originclientservice.exe"],
               folders: [#"\electronic arts\ea desktop\"#, #"\program files (x86)\origin\"#, #"\program files\origin\"#],
               inGameFolder: ["eaappinstaller.exe"], standsApart: true),
        Family(name: "Rockstar Games Launcher",
               programs: ["rockstarservice.exe", "rockstarsteamhelper.exe", "rockstarerrorhandler.exe", "launcherpatcher.exe",
                          "socialclubhelper.exe"],
               folders: [#"\rockstar games\launcher\"#, #"\rockstar games\social club\"#],
               // The redirectors: Steam's launch option of both GTA V versions, and what it starts for Red Dead Redemption 2.
               inGameFolder: ["playgtav.exe", "playrdr2.exe", "rockstar-games-launcher.exe", "social-club-setup.exe"], standsApart: true),
        Family(name: "Paradox Launcher", programs: ["paradox launcher.exe"], folders: [#"\paradox interactive\launcher\"#]),
        Family(name: "Wargaming Game Center", programs: ["wgc.exe", "wgc_renderer_host.exe"], folders: [#"\wargaming.net\gamecenter\"#]),
        Family(name: "Gaijin Launcher", programs: [], folders: [#"\gaijin\"#]),
        Family(name: "Glyph", programs: ["glyphclient.exe", "glyphclientapp.exe", "glyphdownloader.exe"], folders: [#"\glyph\"#]),
        Family(name: "MY.GAMES Game Center", programs: [], folders: [#"\appdata\local\gamecenter\"#]),
        Family(name: "Netmarble Launcher", programs: [], folders: [#"\netmarble\"#]),
        Family(name: "Nexon Launcher", programs: ["nexon_launcher.exe", "nexonlauncher.exe"], folders: [#"\nexon\nexon launcher\"#]),
    ]

    /// The program of a Windows command line as Wine shows it, lower-cased: its path up to ".exe" ("c:\…\upc.exe"), nil for
    /// anything else.
    static func program(ofCommand command: String) -> String? {
        let lower = command.lowercased()
        guard let end = lower.range(of: ".exe") else { return nil }
        return String(lower[..<end.upperBound])
    }

    /// The launcher a program belongs to, by its Windows path ("C:\…\Ubisoft Game Launcher\UplayWebCore.exe") or by its name
    /// alone (a log line, a command started with a bare name); nil for any other program.
    static func family(ofPath path: String) -> String? { launcher(ofPath: path)?.name }

    private static func launcher(ofPath path: String) -> Family? {
        let lower = path.lowercased().replacingOccurrences(of: "/", with: #"\"#)
        let name = fileName(lower)
        return families.first { family in
            family.folders.contains(where: lower.contains) || family.programs.contains(name) || family.inGameFolder.contains(name)
        }
    }

    private static func fileName(_ path: String) -> String {
        path.split(separator: "\\").last.map(String.init) ?? path
    }

    /// Whether a start sets this launcher's processes apart (Family.standsApart).
    static func standsApart(_ name: String) -> Bool { families.first { $0.name == name }?.standsApart == true }

    /// The launcher of a process's command line (GameProcesses.Entry.command).
    static func family(ofCommand command: String) -> String? {
        program(ofCommand: command).flatMap(family(ofPath:))
    }

    /// `table` as a start reads it. Which processes are the game's is told by its folder in their command lines
    /// (GameProcesses.runsFrom) – but Rockstar's launcher is given that folder (`-steamLocation "…"`), and its redirector and
    /// installer lie in it. They passed for the game: a sign-in or an installer's window for its picture, which may confirm
    /// a way, the redirector's wait for a game that runs. Here a launcher outside the folder goes by its program alone, and
    /// its programs inside as if they lay with it – then every rule for a launcher's processes holds for them. `folders`:
    /// the games' (Game.windowsFolderMarker); a Mac game's says nothing here. For judging a start only: what ends a game,
    /// and what says whether one may still run, goes by the list as it is.
    static func apart(_ table: [GameProcesses.Entry], folders: [String]) -> [GameProcesses.Entry] {
        let folders = folders.filter { !$0.hasPrefix("/") }.map { $0.lowercased() }
        guard !folders.isEmpty else { return table }
        return table.map { entry in
            guard GameProcesses.isWindows(entry.command) else { return entry }
            let command = entry.command.lowercased()
            guard let folder = folders.first(where: command.contains), let program = program(ofCommand: command),
                  let family = launcher(ofPath: program), family.standsApart
            else { return entry }
            var entry = entry
            if !program.contains(folder) {
                entry.command = program
            } else if family.inGameFolder.contains(fileName(program)), let home = family.folders.first {
                entry.command = "c:" + home + fileName(program)
            }
            return entry
        }
    }

    /// The launcher processes of `table` that aren't the game's: a program in the game's own folder (`marker`,
    /// Game.windowsFolderMarker) is the game's whatever its name – Paradox's dowser.exe, Ubisoft's installer – but for the
    /// programs of a launcher's own there (`apart`).
    static func processes(in table: [GameProcesses.Entry], marker: String?) -> [pid_t: String] {
        let folder = marker?.lowercased()
        var found: [pid_t: String] = [:]
        for entry in apart(table, folders: marker.map { [$0] } ?? []) {
            let command = entry.command.lowercased()
            if let folder, command.contains(folder) { continue }
            if let family = family(ofCommand: command) { found[entry.pid] = family }
        }
        return found
    }
}

/// How a start goes on once the game's own process is gone and another company's launcher may have it (Starters): the
/// launcher signs in, updates, and starts the game again – or doesn't. A pure decision, a look a second
/// (LibraryModel.waitThroughStarter). Nothing here changes the game's way: the game is judged once it's back, as every
/// start is, and a launcher that ends or waits too long gets a word to the player, never another way.
struct StarterWait {
    /// What one look at the processes saw.
    struct Look: Equatable {
        /// A process of the game's own folder runs.
        var gameRuns: Bool
        /// The launcher processes running now.
        var starters: [Seen]
    }

    /// One launcher process.
    struct Seen: Equatable {
        var pid: pid_t
        var family: String
        /// When it started; nil when that isn't known.
        var started: Date?
        /// Its window on the screen shown, of a size to answer in (GameProcesses.starterWindow); nil without one.
        var window: Int?
    }

    enum Step: Equatable {
        /// No launcher has the start: the game's end is judged as before.
        case notStarter
        /// Not decided yet: the game's own launcher runs, nothing shows yet that it took the start.
        case pending
        /// The game's own process runs again: it's judged from here, as at any start.
        case gameBack
        /// The launcher has the start and shows nothing: the curtain stays with a quiet line.
        case opens(String)
        /// The launcher shows a window (a sign-in, an update): the curtain makes way under it, the player answers.
        case asks(String, window: Int, owner: pid_t)
        /// The wait is over without the game: a word to the player, no other way.
        case over(End)
    }

    enum End: Equatable {
        /// The launcher ended, the game never came.
        case starterEnded(String)
        /// The launcher still runs, but in `quietLimit` without a window – or `windowLimit` with one – no game came.
        case tooLong(String)

        var starter: String {
            switch self {
            case .starterEnded(let name), .tooLong(let name): return name
            }
        }

        /// For the start's record (StartEvidence): no word of the way, which wasn't the matter.
        var record: String {
            switch self {
            case .starterEnded: return "its launcher ended without starting it"
            case .tooLong: return "its launcher didn't start it in time"
            }
        }
    }

    /// What the wait came to, for the start (LibraryModel.waitThroughStarter).
    enum Outcome: Equatable {
        /// No launcher had the start: the game's end is judged as before.
        case notStarter
        /// The game runs again: judged from its first seconds on, as at any start.
        case gameBack
        /// The launcher didn't start it: a word to the player, the way stays.
        case over(End)
        /// A new start, or the player went back to Nightforge.
        case cancelled
    }

    /// A process start is known to the second: a launcher that started this little before Play counts as started by it.
    static let startedMargin: TimeInterval = 2
    /// How long the game's own launcher may take to show that it has the start – a window, or a program started since Play –
    /// before the game's end is judged as before. One already running from an earlier start hands over this way too.
    static let handOverGap: TimeInterval = 15
    /// How long the launcher may run without a window and without the game: an update of its own, signing in by itself.
    /// Long enough for Ubisoft Connect's update at a first start, short enough that a launcher that draws nothing doesn't
    /// hold the curtain for good (Far Cry 3: UplayWebCore.exe started again and again and never drew, 13.12.2026).
    static let quietLimit: TimeInterval = 180
    /// With a window up the player is at it; past this the wait ends all the same.
    static let windowLimit: TimeInterval = 1800
    /// A launcher that updated itself ends and starts again: gone this long, it has ended.
    static let goneGrace: TimeInterval = 20
    /// How long a game that starts through a launcher is followed past its first seconds for a hand-over, without a picture
    /// (LibraryModel.followsToPicture): Far Cry 3's first start ran Steam's install scripts for about two and a half minutes
    /// before the game, which then handed over (13.12.2026).
    static let followLimit: TimeInterval = 600

    /// When Play was pressed for this start.
    let play: Date
    /// The launcher the game's files name (GameAnalysis.launcher); nil when they name none.
    let known: String?
    /// The game's own lines or files say it failed (a crash report, its graphics layer's error): then its end is its own,
    /// judged as before, whatever a launcher does meanwhile.
    let gameFailed: Bool
    /// A process of the game's own ran in this start. If none did, a launcher that stands apart (Starters) has the start
    /// although it runs since an earlier one: Steam hands EA's games to an EA app that may be open already.
    let gameSeen: Bool

    /// The launcher that has the start, once it has it.
    private(set) var holder: String?
    /// The launcher processes seen while it had the start: Far Cry 3's UplayWebCore.exe came about every half minute.
    private(set) var programsSeen = Set<pid_t>()
    private var since: Date?
    private var quietSince: Date?
    private var windowSince: Date?
    private var goneSince: Date?

    init(play: Date, known: String?, gameFailed: Bool = false, gameSeen: Bool = true) {
        self.play = play
        self.known = known
        self.gameFailed = gameFailed
        self.gameSeen = gameSeen
    }

    /// A launcher process that started with this Play.
    func startedSincePlay(_ seen: Seen) -> Bool {
        seen.started.map { $0 >= play.addingTimeInterval(-Self.startedMargin) } == true
    }

    /// The launcher processes that may have this start: the game's own launcher's, and any launcher started since Play
    /// (one the files don't name). An EA app left open from another game isn't this one's.
    func relevant(_ starters: [Seen]) -> [Seen] {
        starters.filter { $0.family == known || $0.family == holder || startedSincePlay($0) }
    }

    mutating func look(_ look: Look, now: Date) -> Step {
        let first = since ?? now
        since = first
        // The game's process again – through its launcher, or by itself when its files name one. Without either it's the
        // game's own business, judged as before.
        if look.gameRuns { return holder != nil || known != nil ? .gameBack : .notStarter }
        let starters = relevant(look.starters)
        guard let holder else {
            if gameFailed { return .notStarter }
            // Started since Play, or the game's own launcher showing a window: it has the start.
            if let taker = starters.first(where: startedSincePlay)
                ?? starters.first(where: { $0.family == known && ($0.window != nil || !gameSeen && Starters.standsApart($0.family)) }) {
                self.holder = taker.family
                return self.look(look, now: now)
            }
            return known != nil && now.timeIntervalSince(first) < Self.handOverGap ? .pending : .notStarter
        }
        let its = starters.filter { $0.family == holder }
        programsSeen.formUnion(its.map(\.pid))
        guard !its.isEmpty else {
            windowSince = nil
            let gone = goneSince ?? now
            goneSince = gone
            return now.timeIntervalSince(gone) >= Self.goneGrace ? .over(.starterEnded(holder)) : .opens(holder)
        }
        goneSince = nil
        if let asking = its.first(where: { $0.window != nil }), let window = asking.window {
            quietSince = nil
            let shown = windowSince ?? now
            windowSince = shown
            return now.timeIntervalSince(shown) >= Self.windowLimit ? .over(.tooLong(holder)) : .asks(holder, window: window, owner: asking.pid)
        }
        windowSince = nil
        let quiet = quietSince ?? now
        quietSince = quiet
        return now.timeIntervalSince(quiet) >= Self.quietLimit ? .over(.tooLong(holder)) : .opens(holder)
    }

    // MARK: - What the player sees

    /// The curtain's line and sentence while the launcher has the start: one quiet line, the sentence what comes next.
    static func curtainWords(_ step: Step) -> (line: String, detail: String?)? {
        switch step {
        case .opens(let name):
            return (L10n.t("Waiting for %@ …", name), nil)  // nothing to do: one line
        case .asks(let name, _, _):
            return (L10n.t("%@ is asking something", name), L10n.t("Answer in its window, then the game starts."))
        case .over(let end):
            return (endLine(end), L10n.t("You'll be back in the library in a moment."))
        case .notStarter, .pending, .gameBack:
            return nil
        }
    }

    /// The end on the curtain, a moment before the library.
    static func endLine(_ end: End) -> String {
        switch end {
        case .starterEnded(let name): return L10n.t("%@ closed before the game started.", name)
        case .tooLong(let name): return L10n.t("%@ didn't start the game.", name)
        }
    }

    /// The word on the game's page afterwards: what happened and what the player can do. Not a word about ways or graphics:
    /// those weren't the matter.
    static func pageNote(_ end: End, game: String) -> String {
        switch end {
        case .starterEnded(let name): return L10n.t("%@ closed before %@ started. Press Play to try again.", name, game)
        case .tooLong(let name): return L10n.t("%@ hasn't started %@. Press Play to try again.", name, game)
        }
    }

    /// For wine.log: what the wait came to.
    static func logLine(_ end: End, game: String, waited: TimeInterval, programs: Int) -> String {
        let why: String
        switch end {
        case .starterEnded(let name): why = "\(name) ended without starting the game"
        case .tooLong(let name): why = "\(name) runs on, but neither a window of its nor the game came in time"
        }
        return "Launcher of \(game): \(why), after \(Int(waited)) s and \(programs) of its programs – a word to the player, the way stays"
    }
}

/// The curtain's wait while a launcher that stands apart (Starters) has the start and no process of the game's own is there:
/// its redirector waits, or Steam opened the launcher by an address. The redirector once passed for the game and kept the
/// curtain up; without a game the curtain's watch would end at its first look. A look at a time (LibraryModel's curtain
/// watch); a start that is judged goes over to StarterWait after its first seconds.
struct StarterHold {
    enum Step: Equatable {
        /// No such launcher: as before.
        case none
        /// The launcher has the start: the curtain stays, with its line.
        case holds(String)
        /// It ended, or showed nothing for `StarterWait.quietLimit`: the start is over.
        case over

        var holder: String? { if case .holds(let name) = self { return name } else { return nil } }
    }

    let play: Date
    /// The launcher the game's files name.
    let known: String?
    private var holder: String?
    private var lastSeen: Date?
    private var quietSince: Date?

    init(play: Date, known: String?) {
        self.play = play
        self.known = known
    }

    /// `gameSeen`: a process of the game's own was there under this curtain. Then the files alone hold nothing: EA's
    /// `__Installer` folder also lies in games that start without the EA app.
    mutating func look(_ starters: [StarterWait.Seen], gameSeen: Bool = false, now: Date) -> Step {
        let its = StarterWait(play: play, known: known).relevant(starters).filter { Starters.standsApart($0.family) }
        if let first = its.first {
            holder = first.family
            lastSeen = now
            let quiet = its.contains { $0.window != nil } ? now : quietSince ?? now
            quietSince = quiet
            return now.timeIntervalSince(quiet) < StarterWait.quietLimit ? .holds(first.family) : .over
        }
        // Not there yet, or between two of its programs.
        guard let name = holder ?? known.flatMap({ !gameSeen && Starters.standsApart($0) ? $0 : nil }) else { return .none }
        let gone = lastSeen ?? now
        lastSeen = gone
        return now.timeIntervalSince(gone) < StarterWait.goneGrace ? .holds(name) : .over
    }
}

extension GameProcesses {
    /// `presence` as a start judges it: a launcher's processes set apart (Starters.apart), so that the game is there only
    /// by its own.
    nonisolated static func startPresence(of id: String, folders: [String: String], in listing: ProcessListing<[Entry]>) -> Presence {
        presence(of: id, folders: folders, in: listing.map { Starters.apart($0, folders: Array(folders.keys)) })
    }

    /// The same for the list asked for now (the last good one stands in while `ps` is down).
    nonisolated static func startPresence(of id: String, folders: [String: String]) -> Presence {
        startPresence(of: id, folders: folders, in: lookup(allowOld: true))
    }

    /// `curtainLook` during a start: a launcher's window is the launcher's, not the game's picture (Starters.apart).
    nonisolated static func startLook(marker: String?, folder: String?, front: pid_t?, in listing: ProcessListing<[Entry]>) -> CurtainLook? {
        curtainLook(marker: marker, folder: folder, front: front,
                    in: listing.map { Starters.apart($0, folders: marker.map { [$0] } ?? []) })
    }

    nonisolated static func startLook(marker: String?, folder: String?, front: pid_t?) -> CurtainLook? {
        startLook(marker: marker, folder: folder, front: front, in: lookup(allowOld: true))
    }

    /// The windows of `pids` a player answers in, front to back: on the screen shown, at a level a window or a question can
    /// be at (`questionLevel`), not see-through, at least 200 × 100 – a sign-in, an update's progress, the launcher's own
    /// window. Its number and its process.
    nonisolated static func starterWindows(_ windows: [[String: Any]], pids: Set<pid_t>) -> [(number: Int, owner: pid_t)] {
        windows.compactMap { window in
            guard let owner = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pids.contains(owner),
                  questionLevel((window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0),
                  (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0,
                  let frame = bounds(window), frame.width >= 200, frame.height >= 100,
                  let number = (window[kCGWindowNumber as String] as? NSNumber)?.intValue
            else { return nil }
            return (number, owner)
        }
    }

    /// The same for the windows on screen now.
    nonisolated static func starterWindows(_ pids: Set<pid_t>) -> [(number: Int, owner: pid_t)] {
        guard !pids.isEmpty, let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        return starterWindows(windows, pids: pids)
    }

    /// The launcher processes of `table` (Starters) as StarterWait sees them: when each started and its first window.
    nonisolated static func starterLook(in table: [Entry], marker: String?) -> [StarterWait.Seen] {
        let found = Starters.processes(in: table, marker: marker)
        let windows = starterWindows(Set(found.keys))
        return found.keys.sorted().map { pid in
            StarterWait.Seen(pid: pid, family: found[pid] ?? "", started: started(pid),
                             window: windows.first { $0.owner == pid }?.number)
        }
    }
}

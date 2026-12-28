import Foundation

/// Games of the Windows Steam in Nightforge's own prefix, kept up to date by Steam itself (docs/recherche/updates.md,
/// sections 1.2, 1.3 and 8). Steam's "0" per game means "use the global setting", and the global one, "let Steam decide",
/// puts a game that wasn't played lately days behind (content_log: "Update delayed for 878817 secs"). "2" is
/// "immediately download updates" – but a date Steam has put an update off to before ("ScheduledAutoUpdate") holds under
/// "2" too (21.12.: a game on "2" stayed unloaded, its date nine days ahead), so that goes with it. Whether Steam takes a
/// date of "0" for "now" is not seen yet. Only with the switch for background updates on.
enum SteamAutoUpdate {
    /// The manifest's text with the game's "AutoUpdateBehavior" set to "2", every other byte as it was (indentation, order,
    /// line ends); nil when there is nothing to change: the key is missing or isn't "0" ("1", only at the game's start, and "3"
    /// are the player's choices), the game's update is paused, or the file isn't a clean manifest.
    static func immediate(_ text: String) -> String? {
        guard balanced(text), let state = VDF.parse(text)?["AppState"], state["AutoUpdateBehavior"]?.string == "0", !paused(state)
        else { return nil }
        return replacing("AutoUpdateBehavior", "0", with: "2", in: text)
    }

    /// The manifest's text with a date still to come in "ScheduledAutoUpdate" set to "0", every other byte as it was; nil
    /// when there is nothing to change. Only for a game on "2" that isn't paused, with or without an update open: a date
    /// outlives its update, and Steam put the next one off to it as well (content_log, 14. to 20.12.). A date that's over
    /// holds nothing up and stays.
    static func undated(_ text: String, now: Date) -> String? {
        guard balanced(text), let state = VDF.parse(text)?["AppState"], state["AutoUpdateBehavior"]?.string == "2", !paused(state),
              let date = state["ScheduledAutoUpdate"]?.string, let seconds = Int64(date), Double(seconds) > now.timeIntervalSince1970
        else { return nil }
        return replacing("ScheduledAutoUpdate", date, with: "0", in: text)
    }

    /// A manifest written so that Steam loads its game's update at its next start: what `asked` did to it.
    struct Asked: Equatable {
        var text: String
        /// Its "AutoUpdateBehavior" before: written back afterwards (SteamUpdateWishes).
        var before: String
        /// For the log: what was changed, so a live test sees what Steam was given.
        var changes: [String]
    }

    /// The manifest's text for an update the player wants now: "AutoUpdateBehavior" "2" whatever it was, a date still to come
    /// off, and – unlike `immediate`, which leaves both alone – the pause and Steam's last failure too, as with a download
    /// carried on (Engine.unpauseDownload): the player just pressed "Update". Every other byte as it was; nil when it isn't
    /// a clean manifest with that key.
    static func asked(_ text: String, now: Date) -> Asked? {
        guard balanced(text), let state = VDF.parse(text)?["AppState"], let before = state["AutoUpdateBehavior"]?.string else { return nil }
        var asked = Asked(text: text, before: before, changes: [])
        func set(_ key: String, _ old: String, _ new: String, _ what: String) -> Bool {
            guard let text = replacing(key, old, with: new, in: asked.text) else { return false }
            asked.text = text
            asked.changes.append(what)
            return true
        }
        if before != "2", !set("AutoUpdateBehavior", before, "2", "update behaviour \(before) → 2") { return nil }
        if let date = state["ScheduledAutoUpdate"]?.string, let seconds = Int64(date), Double(seconds) > now.timeIntervalSince1970,
           !set("ScheduledAutoUpdate", date, "0", "later date \(date) → 0") { return nil }
        if let flags = state["StateFlags"]?.string, let value = Int(flags), value & 512 != 0,
           !set("StateFlags", flags, "\(value & ~512)", "pause taken off") { return nil }
        if let result = state["UpdateResult"]?.string, result != "0", !set("UpdateResult", result, "0", "last result \(result) → 0") { return nil }
        return asked
    }

    /// The manifest's text with the player's own "AutoUpdateBehavior" back; nil when there's nothing to put back, as when they
    /// have set another since.
    static func restored(_ text: String, to before: String) -> String? {
        guard before != "2", balanced(text), VDF.parse(text)?["AppState"]?["AutoUpdateBehavior"]?.string == "2" else { return nil }
        return replacing("AutoUpdateBehavior", "2", with: before, in: text)
    }

    /// Paused, by the player or by Steam (StateFlags 512).
    private static func paused(_ state: VDF) -> Bool {
        (state["StateFlags"]?.string.flatMap { Int($0) } ?? 0) & 512 != 0
    }

    /// `text` with the value of `key`, now `old`, replaced; nil unless the key stands there exactly once (else there's no
    /// telling which one Steam reads).
    private static func replacing(_ key: String, _ old: String, with new: String, in text: String) -> String? {
        guard let line = try? NSRegularExpression(pattern: #"^[ \t]*"\#(key)"[ \t]+"([^"\r\n]*)""#, options: [.anchorsMatchLines, .caseInsensitive])
        else { return nil }
        let found = line.matches(in: text, range: NSRange(text.startIndex..., in: text))
        guard found.count == 1, let value = found.first?.range(at: 1), (text as NSString).substring(with: value) == old else { return nil }
        return (text as NSString).replacingCharacters(in: value, with: new)
    }

    /// Every brace closed, none outside the quotes left over: the parser takes a cut-off file as it comes.
    private static func balanced(_ text: String) -> Bool {
        var depth = 0, quoted = false, escaped = false
        for character in text {
            if escaped { escaped = false; continue }
            switch character {
            case "\\" where quoted: escaped = true
            case "\"": quoted.toggle()
            case "{" where !quoted: depth += 1
            case "}" where !quoted:
                depth -= 1
                if depth < 0 { return false }
            default: break
            }
        }
        return depth == 0 && !quoted
    }

    /// What `apply` did: games set to "2", and dates still to come set to "0" (often of the same games).
    struct Applied: Equatable {
        var atOnce = 0
        var undated = 0

        /// For the log, so a live test sees both.
        var lines: [String] {
            (atOnce > 0 ? ["Updates: \(atOnce) Steam game\(atOnce == 1 ? "" : "s") set to update at once, before Steam starts"] : [])
                + (undated > 0 ? ["Updates: Steam's later update date set to 0 for \(undated) game\(undated == 1 ? "" : "s"), before Steam starts"] : [])
        }
    }

    /// The manifests of these libraries set to "2" and rid of a later date, each written whole through a rename; one that is
    /// read-only, can't be read as UTF-8 or isn't clean stays as it is. Only for a Steam that is surely not running: it keeps
    /// the manifests in memory and writes them back when it ends.
    @discardableResult
    static func apply(to steamapps: [URL], steamRunning: Bool, now: Date = Date(), fileManager: FileManager = .default,
                      defaults: UserDefaults = .standard) -> Applied {
        var applied = Applied()
        guard !steamRunning else { return applied }
        for folder in steamapps {
            let files = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
                guard fileManager.isWritableFile(atPath: file.path), let data = try? Data(contentsOf: file),
                      let text = String(data: data, encoding: .utf8) else { continue }
                let set = immediate(text)
                let sooner = undated(set ?? text, now: now)
                guard let new = sooner ?? set else { continue }
                // Kept before the manifest is written: whatever happens then, it can go back.
                if set != nil { remember(appID(of: file), defaults: defaults) }
                guard (try? Data(new.utf8).write(to: file, options: .atomic)) != nil else { continue }
                if set != nil { applied.atOnce += 1 }
                if sooner != nil { applied.undated += 1 }
            }
        }
        return applied
    }

    /// The games `apply` set from "0" to "2", by app ID: they get the "0" back once the switch is off. Else Steam went on
    /// loading their updates at once, with nothing in Nightforge that says so.
    static let atOnceKey = "steamUpdateAtOnce"

    private static func appID(of manifest: URL) -> String {
        String(manifest.deletingPathExtension().lastPathComponent.dropFirst("appmanifest_".count))
    }

    static func remember(_ appID: String, defaults: UserDefaults) {
        let games = defaults.stringArray(forKey: atOnceKey) ?? []
        if !games.contains(appID) { defaults.set(games + [appID], forKey: atOnceKey) }
    }

    /// The game is removed: loaded again one day, its manifest is a new one, and the player's own choice in it stays.
    static func forget(_ appID: Int, defaults: UserDefaults = .standard) {
        let left = (defaults.stringArray(forKey: atOnceKey) ?? []).filter { $0 != "\(appID)" }
        if left.isEmpty { defaults.removeObject(forKey: atOnceKey) } else { defaults.set(left, forKey: atOnceKey) }
    }

    /// Puts that "0" back in these libraries, for a Steam that is surely not running; how many got it. A value the player
    /// has set since stays. `wanted`: games whose update the player asked for just now keep their "2" for this start. One
    /// on a drive that's unplugged waits for it.
    @discardableResult
    static func giveBack(in steamapps: [URL], wanted: Set<Int> = [], defaults: UserDefaults = .standard) -> Int {
        let games = defaults.stringArray(forKey: atOnceKey) ?? []
        guard !games.isEmpty else { return 0 }
        var left: [String] = [], back = 0
        for appID in games {
            guard Int(appID).map(wanted.contains) != true,
                  let file = steamapps.map({ $0.appendingPathComponent("appmanifest_\(appID).acf") })
                      .first(where: { FileManager.default.isWritableFile(atPath: $0.path) }),
                  let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8) else {
                left.append(appID)
                continue
            }
            guard let new = restored(text, to: "0") else { continue }
            if (try? Data(new.utf8).write(to: file, options: .atomic)) != nil { back += 1 } else { left.append(appID) }
        }
        if left.isEmpty { defaults.removeObject(forKey: atOnceKey) } else { defaults.set(left, forKey: atOnceKey) }
        return back
    }

    /// The libraries Nightforge's Steam knows, without any Steam for Mac's own: its manifests are not ours to touch (a
    /// library on a drive may be on both lists).
    static func libraries(windows: [URL], mac: [URL]) -> [URL] {
        let theirs = Set(mac.map { $0.resolvingSymlinksInPath().standardizedFileURL.path.lowercased() })
        return windows.filter { !theirs.contains($0.resolvingSymlinksInPath().standardizedFileURL.path.lowercased()) }
    }

    /// The libraries of Nightforge's Steam, as its libraryfolders.vdf lists them.
    static func ownLibraries(steamRoot: URL, bottle: Bottle) -> [URL] {
        libraries(windows: LibraryScanner.libraryFolders(steamRoot: steamRoot, bottle: bottle),
                  mac: LibraryScanner.libraryFolders(steamRoot: MacSteam.root, bottle: MacSteam.bottle))
    }

    /// Just before Nightforge starts this Steam, which isn't running: all its libraries. With the switch off, what it set goes back.
    static func applyBeforeStart(steamRoot: URL, bottle: Bottle, steamRunning: Bool, enabled: Bool = Prefs.backgroundUpdates,
                                 defaults: UserDefaults = .standard) {
        guard !steamRunning, enabled || defaults.stringArray(forKey: atOnceKey)?.isEmpty == false else { return }
        let libraries = ownLibraries(steamRoot: steamRoot, bottle: bottle)
        guard !enabled else {
            return apply(to: libraries, steamRunning: false, defaults: defaults).lines.forEach { GameLog.note($0) }
        }
        let back = giveBack(in: libraries, wanted: SteamUpdateWishes.wantedNow, defaults: defaults)
        if back > 0 { GameLog.note("Updates: the switch is off, \(back) Steam game\(back == 1 ? " has its" : "s have their") own update behaviour back (2 → 0)") }
    }

    /// What Steam does by itself about an installed game's update, by its manifest.
    enum Standing: Equatable {
        /// Nothing to wait for: no update (`UpdateState.isPending`) – or one Steam doesn't load by itself: paused (StateFlags
        /// 512, by the player or by Steam), out of room (UpdateResult 12, as with a download: Steam leaves it paused), of a
        /// game the player set to update only when it starts (AutoUpdateBehavior 1), or put off by Steam to a date still to
        /// come (ScheduledAutoUpdate; it doesn't load before, 20.12.: one stood nine hours at "delayed for 290264 secs"). Not yet installed games are downloads of
        /// the player's (flag 4 missing).
        case nothing
        /// Steam has it to load, sooner or later.
        case waiting
        /// Steam is at it now.
        case loading
    }

    static func standing(_ state: VDF, now: Date) -> Standing {
        func text(_ key: String) -> String? { state[key]?.string }
        func number(_ key: String) -> Double { text(key).flatMap { Double($0) } ?? 0 }
        let flags = text("StateFlags").flatMap { Int($0) } ?? 0
        let update = UpdateState(flags: flags, toDownload: number("BytesToDownload"), downloaded: number("BytesDownloaded"),
                                 targetBuild: text("TargetBuildID"), build: text("buildid"))
        guard flags & 4 != 0, update.isPending, flags & 512 == 0, text("UpdateResult") != "12", text("AutoUpdateBehavior") != "1"
        else { return .nothing }
        if update.isRunning { return .loading }
        if let date = text("ScheduledAutoUpdate").flatMap({ Int64($0) }), Double(date) > now.timeIntervalSince1970 { return .nothing }
        return .waiting
    }

    /// The most that goes on in these libraries: one update loading, else one waiting.
    static func standing(in steamapps: [URL], now: Date = Date(), fileManager: FileManager = .default) -> Standing {
        open(in: steamapps, now: now, fileManager: fileManager).most
    }

    /// The same with the games' names, the loading ones first.
    static func open(in steamapps: [URL], now: Date = Date(), fileManager: FileManager = .default) -> (most: Standing, names: [String]) {
        var loading: [String] = [], waiting: [String] = []
        for folder in steamapps {
            let files = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
                guard let state = VDF.parse(contentsOf: file)?["AppState"] else { continue }
                let name = state["name"]?.string ?? state["appid"]?.string ?? "?"
                switch standing(state, now: now) {
                case .loading: loading.append(name)
                case .waiting: waiting.append(name)
                case .nothing: break
                }
            }
        }
        return (loading.isEmpty ? waiting.isEmpty ? .nothing : .waiting : .loading, loading.sorted() + waiting.sorted())
    }
}

/// The Steam updates the player asked for with "Update", from the press to the start of Steam that takes them: only then may
/// their manifests be written (Engine.startSteam). What a manifest had before outlives Nightforge, and goes back at the
/// first start of Steam after the update – also with the switch for background updates off, and for a game the player set
/// to "only when it starts".
enum SteamUpdateWishes {
    private struct State {
        var wanted: Set<Int> = []
        /// When each one's manifest was written, just before a start of Steam.
        var asked: [Int: Date] = [:]
    }

    private static let state = LockedValue(State())
    static let beforeKey = "steamUpdateBefore"

    static func want(_ appID: Int, _ wanted: Bool) {
        state.withLock {
            if wanted { $0.wanted.insert(appID) } else { $0.wanted.remove(appID) }
            $0.asked[appID] = nil
        }
    }

    static var wantedNow: Set<Int> { state.withLock { $0.wanted } }
    static func askedAt(_ appID: Int) -> Date? { state.withLock { $0.asked[appID] } }
    /// One of them hasn't had a start of Steam yet.
    static var needsStart: Bool { state.withLock { !$0.wanted.isSubset(of: $0.asked.keys) } }

    /// Just before Nightforge starts its Steam, which isn't running, and before `SteamAutoUpdate.applyBeforeStart`.
    static func applyBeforeStart(steamRoot: URL, bottle: Bottle, now: Date = Date()) {
        let wanted = state.withLock { $0.wanted }
        guard !wanted.isEmpty || !(UserDefaults.standard.dictionary(forKey: beforeKey) ?? [:]).isEmpty else { return }  // the usual start
        apply(wanted, in: SteamAutoUpdate.ownLibraries(steamRoot: steamRoot, bottle: bottle), now: now).forEach { GameLog.note($0) }
        // One that couldn't be written had its start too: another would change nothing.
        state.withLock { state in wanted.forEach { state.asked[$0] = now } }
    }

    /// Writes the wanted games' manifests in these libraries, and puts the others' own setting back. `background`: the switch
    /// for background updates, under which a "0" is "2" anyway (SteamAutoUpdate.immediate). The answer is what to log.
    static func apply(_ wanted: Set<Int>, in steamapps: [URL], now: Date, background: Bool = Prefs.backgroundUpdates,
                      defaults: UserDefaults = .standard) -> [String] {
        var before = defaults.dictionary(forKey: beforeKey) as? [String: String] ?? [:]
        var lines: [String] = []
        for appID in wanted.union(before.keys.compactMap { Int($0) }).sorted() {
            // Not there: on a drive that's unplugged, say. Its setting waits.
            guard let file = steamapps.map({ $0.appendingPathComponent("appmanifest_\(appID).acf") })
                .first(where: { FileManager.default.isWritableFile(atPath: $0.path) }),
                  let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8) else { continue }
            let name = VDF.parse(text)?["AppState"]?["name"]?.string ?? "\(appID)"
            if wanted.contains(appID) {
                guard let new = SteamAutoUpdate.asked(text, now: now) else {
                    lines.append("Updates: \(name)'s manifest can't be set for its update, it stays as it is")
                    continue
                }
                // Kept before the manifest is written: whatever happens then, it can go back.
                if new.before != "2", before["\(appID)"] == nil {
                    before["\(appID)"] = new.before
                    defaults.set(before, forKey: beforeKey)
                }
                guard (try? Data(new.text.utf8).write(to: file, options: .atomic)) != nil else { continue }
                lines.append("Updates: \(name) is to load at this start of Steam, as the player asked ("
                             + (new.changes.isEmpty ? "its manifest had it so already" : new.changes.joined(separator: ", ")) + ")")
            } else if let old = before["\(appID)"] {
                if !(old == "0" && background), let new = SteamAutoUpdate.restored(text, to: old) {
                    guard (try? Data(new.utf8).write(to: file, options: .atomic)) != nil else { continue }
                    lines.append("Updates: \(name) has its own update behaviour back (2 → \(old))")
                } else if old == "0", background {
                    SteamAutoUpdate.remember("\(appID)", defaults: defaults)  // it goes back when the switch goes off
                }
                before["\(appID)"] = nil
                defaults.set(before, forKey: beforeKey)
            }
        }
        return lines
    }

    /// What Steam's manifests say for an update the player wants: the game's own state, whether Steam ran out of room, and
    /// how much Steam has loaded of the others it's loading (nil: of none; not looked at while this one loads).
    static func look(_ game: Game, in steamapps: [URL]) -> (update: UpdateState?, noRoom: Bool, others: Int64?) {
        let own = "appmanifest_\(game.appID).acf"
        let update = LibraryScanner.updateState(of: game)
        let noRoom = VDF.parse(contentsOf: LibraryScanner.steamapps(of: game).appendingPathComponent(own))?["AppState"]?["UpdateResult"]?.string == "12"
        if let update, update.isRunning, update.flags & 512 == 0 { return (update, noRoom, nil) }
        var others: Int64?
        for folder in steamapps {
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" && file.lastPathComponent != own {
                guard let state = VDF.parse(contentsOf: file)?["AppState"], let flags = state["StateFlags"]?.string.flatMap({ Int($0) }),
                      flags & 512 == 0, UpdateState(flags: flags, toDownload: 0, downloaded: 0).isRunning else { continue }
                let staged = state["appid"]?.string.flatMap { Int($0) }.map { LibraryScanner.stagedSoFar($0, in: folder) } ?? 0
                others = (others ?? 0) + max(state["BytesDownloaded"]?.string.flatMap { Double($0) }?.clampedBytes ?? 0, staged)
            }
        }
        return (update, noRoom, others)
    }
}

/// "Continue Download" after a full disk, from the press to the next start of that Steam: a running Steam holds its manifests
/// in memory and writes them back when it ends, the pause with them, so the pause comes off again just before the start.
/// Once: a pause of the player's own after that stays.
enum SteamResumes {
    struct Wish: Hashable {
        let appID: Int
        let steamapps: URL
        /// Steam for Mac's, not the Windows Steam's.
        let mac: Bool
    }

    private static let wanted = LockedValue<Set<Wish>>([])

    static func want(_ wish: Wish) { wanted.withLock { _ = $0.insert(wish) } }

    /// Just before Nightforge starts that Steam, which isn't running.
    static func applyBeforeStart(mac: Bool) {
        let due = wanted.withLock { all in
            defer { all = all.filter { $0.mac != mac } }
            return all.filter { $0.mac == mac }
        }
        for wish in due {
            Engine.unpauseDownload(appID: wish.appID, steamapps: wish.steamapps)
            GameLog.note("The download of app \(wish.appID) carries on with this start of Steam: there is room again")
        }
    }
}

/// What the updater sees of the Windows Steam, as the app finds it.
struct SteamUpdateFacts: Equatable {
    /// Nightforge stopped Steam (SteamOnDemand) and hasn't started it since.
    var asleep = false
    /// Steam for Mac is open: one sign-in at a time, so the Windows Steam stays where it is.
    var macOpen = false
    /// What its games' manifests say about updates.
    var updates = SteamAutoUpdate.Standing.nothing
    /// One waits or loads.
    var waiting: Bool { updates != .nothing }
}

/// One round in which Steam is given the time to look for updates and load them, when the planner's gate is open: it is
/// woken if it sleeps, held awake for a short look at first and as long as it loads (gaps of up to the look's length
/// between two games count as loading), then left to its usual sleep. An update that merely waits holds nothing.
struct SteamUpdateRound {
    /// How long Steam gets for its own look when nothing is waiting.
    static let lookFor: TimeInterval = 10 * 60
    /// The longest one round holds Steam for loading.
    static let longest: TimeInterval = 6 * 3600
    /// An update still waiting after a round (Steam has put it off) is looked at again this often.
    static let retryEvery: TimeInterval = 3600

    enum Step: Equatable {
        case none
        /// Steam sleeps: wake it, and hold it.
        case wake
        /// Steam is up: hold it.
        case begin
        case hold
        /// The look is over, with or without updates left.
        case over(waiting: Bool)
    }

    private(set) var began: Date?
    private var checked: Date?
    /// When Steam was last seen loading in this round.
    private var loaded: Date?
    var holding: Bool { began != nil }

    /// Whether `look` needs to be told what's waiting.
    func needsFacts(now: Date) -> Bool {
        holding || checked.map { now.timeIntervalSince($0) >= Self.retryEvery } ?? true
    }

    mutating func look(now: Date, asleep: Bool, macOpen: Bool, standing: SteamAutoUpdate.Standing) -> Step {
        let waiting = standing != .nothing
        if let began {
            if standing == .loading { loaded = now }
            let age = now.timeIntervalSince(began)
            let quiet = now.timeIntervalSince(loaded ?? began)
            if age < Self.longest, quiet < Self.lookFor { return .hold }
            self.began = nil
            loaded = nil
            checked = now
            return .over(waiting: waiting)
        }
        let age = checked.map { now.timeIntervalSince($0) }
        guard age == nil || age! >= UpdatePlanner.checkEvery || (waiting && age! >= Self.retryEvery) else { return .none }
        guard !(asleep && macOpen) else { return .none }  // not woken under Steam for Mac; asked again at the next look
        began = now
        loaded = standing == .loading ? now : nil
        return asleep ? .wake : .begin
    }

    /// The wake didn't happen: something keeps Steam down; the next try is an hour away.
    mutating func failed(now: Date) {
        began = nil
        loaded = nil
        checked = now
    }

    /// The gate closed: the round ends, and Steam goes by its usual rule. True if one was under way.
    mutating func release(now: Date) -> Bool {
        defer { began = nil; loaded = nil }
        if began != nil { checked = now }
        return began != nil
    }
}

import Foundation

/// Games of the Windows Steam in Nightforge's own prefix, kept up to date by Steam itself (docs/recherche/updates.md,
/// sections 1.2, 1.3 and 8). Steam's "0" per game means "use the global setting", and the global one, "let Steam decide",
/// puts a game that wasn't played lately days behind (content_log: "Update delayed for 878817 secs"). "2" is
/// "immediately download updates". Only with the switch for background updates on.
enum SteamAutoUpdate {
    /// The manifest's text with the game's "AutoUpdateBehavior" set to "2", every other byte as it was (indentation, order,
    /// line ends); nil when there is nothing to change: the key is missing or isn't "0" ("1", only at the game's start, and "3"
    /// are the player's choices), or the file isn't a clean manifest.
    static func immediate(_ text: String) -> String? {
        guard balanced(text), let state = VDF.parse(text)?["AppState"]?.object, state["autoupdatebehavior"]?.string == "0",
              let key = try? NSRegularExpression(pattern: #"^([ \t]*"AutoUpdateBehavior"[ \t]+")0(")"#, options: [.anchorsMatchLines, .caseInsensitive])
        else { return nil }
        let whole = NSRange(text.startIndex..., in: text)
        let found = key.matches(in: text, range: whole)
        guard found.count == 1, let value = found.first?.range(at: 1) else { return nil }  // none, or not to tell which
        let at = NSRange(location: value.location + value.length, length: 1)
        return (text as NSString).replacingCharacters(in: at, with: "2")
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

    /// The manifests of these libraries set to "2", each written whole through a rename; one that is read-only, can't be
    /// read as UTF-8 or isn't clean stays as it is. Only for a Steam that is surely not running: it keeps the manifests in
    /// memory and writes them back when it ends. Returns how many were changed.
    @discardableResult
    static func apply(to steamapps: [URL], steamRunning: Bool, fileManager: FileManager = .default) -> Int {
        guard !steamRunning else { return 0 }
        var changed = 0
        for folder in steamapps {
            let files = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
                guard fileManager.isWritableFile(atPath: file.path), let data = try? Data(contentsOf: file),
                      let text = String(data: data, encoding: .utf8), let new = immediate(text),
                      (try? Data(new.utf8).write(to: file, options: .atomic)) != nil else { continue }
                changed += 1
            }
        }
        return changed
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

    /// Just before Nightforge starts this Steam, which isn't running: all its libraries. Off with the switch.
    static func applyBeforeStart(steamRoot: URL, bottle: Bottle, steamRunning: Bool, enabled: Bool = Prefs.backgroundUpdates) {
        guard enabled, !steamRunning else { return }
        let changed = apply(to: ownLibraries(steamRoot: steamRoot, bottle: bottle), steamRunning: false)
        if changed > 0 { GameLog.note("Updates: \(changed) Steam game\(changed == 1 ? "" : "s") set to update at once, before Steam starts") }
    }

    /// What Steam does by itself about an installed game's update, by its manifest.
    enum Standing: Equatable {
        /// Nothing to wait for: no update (`UpdateState.isPending`) – or one Steam doesn't load by itself: paused (StateFlags
        /// 512, by the player or by Steam), out of room (UpdateResult 12, as with a download: Steam leaves it paused), or of a
        /// game the player set to update only when it starts (AutoUpdateBehavior 1). Not yet installed games are downloads of
        /// the player's (flag 4 missing).
        case nothing
        /// Steam has it to load, sooner or later.
        case waiting
        /// Steam is at it now.
        case loading
    }

    static func standing(_ state: VDF) -> Standing {
        func text(_ key: String) -> String? { state[key]?.string }
        func number(_ key: String) -> Double { text(key).flatMap { Double($0) } ?? 0 }
        let flags = text("StateFlags").flatMap { Int($0) } ?? 0
        let update = UpdateState(flags: flags, toDownload: number("BytesToDownload"), downloaded: number("BytesDownloaded"),
                                 targetBuild: text("TargetBuildID"), build: text("buildid"))
        guard flags & 4 != 0, update.isPending, flags & 512 == 0, text("UpdateResult") != "12", text("AutoUpdateBehavior") != "1"
        else { return .nothing }
        return update.isRunning ? .loading : .waiting
    }

    /// The most that goes on in these libraries: one update loading, else one waiting.
    static func standing(in steamapps: [URL], fileManager: FileManager = .default) -> Standing {
        var most = Standing.nothing
        for folder in steamapps {
            let files = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
                guard let state = VDF.parse(contentsOf: file)?["AppState"] else { continue }
                switch standing(state) {
                case .loading: return .loading
                case .waiting: most = .waiting
                case .nothing: break
                }
            }
        }
        return most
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
/// woken if it sleeps, held awake while an update waits (and for a short look at first), then left to its usual sleep.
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
    var holding: Bool { began != nil }

    /// Whether `look` needs to be told what's waiting.
    func needsFacts(now: Date) -> Bool {
        holding || checked.map { now.timeIntervalSince($0) >= Self.retryEvery } ?? true
    }

    mutating func look(now: Date, asleep: Bool, macOpen: Bool, waiting: Bool) -> Step {
        if let began {
            let age = now.timeIntervalSince(began)
            if age < (waiting ? Self.longest : Self.lookFor) { return .hold }
            self.began = nil
            checked = now
            return .over(waiting: waiting)
        }
        let age = checked.map { now.timeIntervalSince($0) }
        guard age == nil || age! >= UpdatePlanner.checkEvery || (waiting && age! >= Self.retryEvery) else { return .none }
        guard !(asleep && macOpen) else { return .none }  // not woken under Steam for Mac; asked again at the next look
        began = now
        return asleep ? .wake : .begin
    }

    /// The wake didn't happen: something keeps Steam down; the next try is an hour away.
    mutating func failed(now: Date) {
        began = nil
        checked = now
    }

    /// The gate closed: the round ends, and Steam goes by its usual rule. True if one was under way.
    mutating func release(now: Date) -> Bool {
        defer { began = nil }
        if began != nil { checked = now }
        return began != nil
    }
}

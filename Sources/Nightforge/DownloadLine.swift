import Foundation

/// Epic's and GOG's downloads stand in lines of Nightforge's own (downloads.json). One that can't go on right now keeps
/// its place and its half-done files: nobody is signed in, the Mac has no network, its drive is unplugged. Given up
/// instead, a whole line was gone within seconds, each with an error of its own, though nothing was wrong with any of
/// them. It shows as paused (`Game.downloadPaused`: the Mac may sleep) with the reason, and goes on by itself.
enum DownloadLine {
    enum Wait: Hashable {
        case signedOut
        /// The Mac has no network.
        case offline
        /// It has one, and the last try didn't get through to the store (`DownloadHold`).
        case unreachable
        /// The unplugged drive it goes onto, by name.
        case drive(String)
        /// Nothing keeps it: another download of its store comes first. It isn't paused.
        case turn

        /// No way to the store right now, whatever the reason.
        var isConnection: Bool { self == .offline || self == .unreachable }
    }

    /// Why a download into `folder` can't go on now; nil when it can. `held`: `DownloadHold` waits for the next try.
    static func wait(signedIn: Bool, online: Bool, held: Bool = false, folder: URL, volumes: URL = URL(fileURLWithPath: "/Volumes")) -> Wait? {
        if !signedIn { return .signedOut }
        if !online { return .offline }
        if held { return .unreachable }
        return LibraryScanner.missingVolume(forLibrary: folder.path, in: Engine.bottle, volumes: volumes).map(Wait.drive)
    }

    /// It may start at any moment: what mustn't run beside a download (a move, an update, taking games over) waits for it.
    /// Not for one that needs the player first, a sign-in or a drive: that can take for ever.
    static func holdsUp(_ wait: Wait?) -> Bool { wait?.isConnection ?? true }

    /// A game in line, with what keeps it from going on.
    struct Place: Equatable {
        let id: String
        let wait: Wait?
    }

    /// What `id` stands there for: what keeps it, its turn, or nil for the one that loads or starts next.
    /// `loading`: the games that load now. `busy`: the store's tool is at something else, an update.
    static func standing(_ id: String, in line: [Place], loading: Set<String>, busy: Bool) -> Wait? {
        guard let place = line.first(where: { $0.id == id }) else { return nil }
        if place.wait != nil || loading.contains(id) { return place.wait }
        if busy || !loading.isEmpty { return .turn }
        return line.first { $0.wait == nil }?.id == id ? nil : .turn
    }

    /// The words for a download nothing comes down for, wherever one shows; nil while it loads or is about to.
    /// Steam's pause has no reason Nightforge knows.
    static func words(of game: Game) -> String? {
        if game.downloadNeedsSpace != nil { return L10n.t("Paused – not enough space") }
        switch game.downloadWait {
        case .signedOut: return L10n.t("Paused – sign in to %@", game.provider.label)
        case .offline: return L10n.t("Paused – no internet")
        case .unreachable: return L10n.t("Paused – %@ can't be reached", game.provider.label)
        case .drive(let name): return L10n.t("Paused – connect %@", name)
        case .turn: return L10n.t("Waiting in line")
        case nil: return game.downloadPaused ? L10n.t("Paused") : nil
        }
    }

    /// How a download's log ends says that the store couldn't be reached. macOS calls the network fine while a router
    /// has no internet; the tools say it in Python's words, some lines before their last one.
    static func connectionLost(inLog text: String) -> Bool {
        let end = text.split(whereSeparator: \.isNewline).suffix(30).map { $0.lowercased() }
        if end.contains(where: { $0.contains("disk space") }) { return false }
        return end.contains { line in signs.contains(where: line.contains) }
    }

    private static let signs = ["connectionerror", "connecttimeout", "readtimeout", "read timed out", "max retries exceeded", "nameresolutionerror",
                                "failed to resolve", "nodename nor servname", "network is unreachable", "connection aborted", "connection reset",
                                "http request for login failed"]
}

/// After a lost connection nothing of that store's starts for a while: a minute, then twice as long each time, ten at most.
struct DownloadHold: Equatable {
    static let first: TimeInterval = 60
    static let longest: TimeInterval = 600

    private(set) var until: Date?
    private var pause: TimeInterval = 0

    func holds(at now: Date) -> Bool { until.map { now < $0 && $0.timeIntervalSince(now) <= Self.longest } ?? false }

    mutating func lost(at now: Date) {
        // Long after the last one it's a new story.
        let again = until.map { now.timeIntervalSince($0) < Self.longest } ?? false
        pause = again ? min(max(pause, Self.first / 2) * 2, Self.longest) : Self.first
        until = now.addingTimeInterval(pause)
    }

    /// A download came through, or the player asked for one.
    mutating func over() { self = DownloadHold() }
}

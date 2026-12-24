import Foundation

/// Epic's and GOG's downloads stand in lines of Nightforge's own (downloads.json). One that can't go on right now keeps
/// its place and its half-done files: nobody is signed in, the Mac has no network, its drive is unplugged. Given up
/// instead, a whole line was gone within seconds, each with an error of its own, though nothing was wrong with any of
/// them. It shows as paused (`Game.downloadPaused`: the Mac may sleep) and goes on by itself.
enum DownloadLine {
    enum Wait: Equatable {
        case signedOut
        case offline
        /// The unplugged drive it goes onto, by name.
        case drive(String)
    }

    /// Why a download into `folder` can't go on now; nil when it can.
    static func wait(signedIn: Bool, online: Bool, folder: URL, volumes: URL = URL(fileURLWithPath: "/Volumes")) -> Wait? {
        if !signedIn { return .signedOut }
        if !online { return .offline }
        return LibraryScanner.missingVolume(forLibrary: folder.path, in: Engine.bottle, volumes: volumes).map(Wait.drive)
    }

    /// It may start at any moment: what mustn't run beside a download (a move, an update, taking games over) waits for it.
    /// Not for one that needs the player first, a sign-in or a drive: that can take for ever.
    static func holdsUp(_ wait: Wait?) -> Bool { wait == nil || wait == .offline }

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

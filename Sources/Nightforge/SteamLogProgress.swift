import Foundation

/// How far Steam on the Windows side is with a download, in its own words. The appmanifest says it only when the download
/// pauses or ends, and what has been unpacked misleads: files pack differently well, so God of War Ragnarök stood at 32 %
/// and 26.8 MB/s while Steam had 40 % and fetched 22 (the user, 23.12.2026). The content log has where the download
/// (re)started, the rate about once a minute, and when it stops. Added up, the evening's three stretches came to within
/// 1.4 % of what Steam wrote into the manifest afterwards.
enum SteamLogProgress {
    enum Phase: Equatable {
        /// Fetching: what is there of what it downloads, and the last rate logged (bytes per second), nil before the first.
        case fetching(done: Int64, total: Int64, speed: Double?)
        /// All fetched, the rest is unpacked or moved into place.
        case applying
        /// Paused, or its Steam ended in good order: the manifest has the last word.
        case stopped

        var fraction: Double? {
            switch self {
            case .fetching(let done, let total, _): return total > 0 ? min(max(Double(done) / Double(total), 0), 0.99) : nil
            case .applying: return 0.99
            case .stopped: return nil
            }
        }
    }

    /// What the log says of one game: the run under way with the rates since, and whether it still fetches.
    struct Run: Equatable {
        struct Rate: Equatable {
            let date: Date
            let bytesPerSecond: Double
        }
        var started: Date
        var done: Int64
        var total: Int64
        var rates: [Rate] = []
        var fetching = true
        var over = false
    }

    /// Steam logs a rate about every 61 s. Longer without one, it isn't fetching any more (it was ended hard, or the Mac slept).
    static let silence: TimeInterval = 150

    static func phase(of run: Run, now: Date) -> Phase? {
        if run.over { return .stopped }
        guard run.total > 0 else { return nil }
        let received = MacSteamProgress.sum(run.rates.map { ($0.date, $0.bytesPerSecond) }, since: run.started, now: now)
        let done = min(run.done + min(received, run.total), run.total)
        // Not fetching before the end: it checks or sorts files, and the log doesn't say how far.
        guard run.fetching else { return Double(done) >= 0.9 * Double(run.total) ? .applying : nil }
        guard now.timeIntervalSince(run.rates.last?.date ?? run.started) <= silence else { return nil }
        let speed = run.rates.last.map(\.bytesPerSecond).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        return .fetching(done: done, total: run.total, speed: speed)
    }

    /// The game's latest run in the log: "update started : download 29530507200/107627197504, …", then its states ("App update
    /// changed : Running Update,Downloading,Staging,"), "None" once it's over. Nil when the log has none, or a new one is
    /// only being prepared.
    static func run(appID: Int, log: String) -> Run? {
        var run: Run?
        let prefix = "AppID \(appID) "
        for line in log.split(whereSeparator: \.isNewline) {
            if let mbps = MacSteamProgress.loggedRate(line) {
                guard run != nil, run?.over == false, let date = MacSteamProgress.date(line) else { continue }
                run?.rates.append(.init(date: date, bytesPerSecond: mbps * 1_000_000 / 8))
                continue
            }
            guard let close = line.firstIndex(of: "]") else { continue }
            let text = line[line.index(after: close)...].drop { $0 == " " }
            guard text.hasPrefix(prefix) else { continue }
            if let amount = text.range(of: "update started : download ") {
                let parts = text[amount.upperBound...].prefix { $0 != "," }.split(separator: "/").compactMap { Int64($0) }
                guard parts.count == 2, parts[0] >= 0, parts[1] > 0, let date = MacSteamProgress.date(line) else { continue }
                run = Run(started: date, done: min(parts[0], Game.largestSize), total: min(parts[1], Game.largestSize))
            } else if text.contains("App update changed :") {
                if text.contains("Running Update") {
                    if run?.over == true { run = nil }  // the next run is being prepared
                    run?.fetching = text.contains("Downloading")
                } else {
                    run?.over = true
                }
            }
        }
        return run
    }

    private struct Known {
        var modified: Date
        var size: Int64
        var run: Run?
        var phase: Phase?
        var at: Date
    }
    private static let known = LockedValue<[String: Known]>([:])

    /// The log's word on a game's download now, nil when it has none. Read again only when Steam wrote something: a few times
    /// a minute, against a look every few seconds (the UI power budget). Reads files: not on the main thread.
    static func look(appID: Int, steamRoot: URL, now: Date = Date()) -> Phase? {
        let log = steamRoot.appendingPathComponent("logs/content_log.txt")
        let facts = try? FileManager.default.attributesOfItem(atPath: log.path)
        guard let modified = facts?[.modificationDate] as? Date, let size = (facts?[.size] as? NSNumber)?.int64Value else {
            known.withLock { $0[key(appID, steamRoot)] = nil }
            return nil
        }
        let last = known.withLock { $0[key(appID, steamRoot)] }
        let run: Run?
        if let last, last.modified == modified, last.size == size {
            run = last.run
        } else {
            run = Self.run(appID: appID, log: (try? MacSteamProgress.tail(of: log)) ?? "")
        }
        let phase = run.flatMap { Self.phase(of: $0, now: now) }.map { never(back: last, run: run, to: $0) }
        known.withLock { $0[key(appID, steamRoot)] = Known(modified: modified, size: size, run: run, phase: phase, at: now) }
        return phase
    }

    /// The last look's word, without reading anything; nil when it's from a while ago.
    static func last(appID: Int, steamRoot: URL, now: Date = Date()) -> Phase? {
        guard let last = known.withLock({ $0[key(appID, steamRoot)] }), now.timeIntervalSince(last.at) < 120 else { return nil }
        return last.phase
    }

    /// Between two rates the last one is taken to go on; a slower next one mustn't take the percentage back.
    private static func never(back last: Known?, run: Run?, to phase: Phase) -> Phase {
        guard case .fetching(let done, let total, let speed) = phase, let last, last.run?.started == run?.started,
              case .fetching(let before, total, _)? = last.phase, before > done
        else { return phase }
        return .fetching(done: before, total: total, speed: speed)
    }

    private static func key(_ appID: Int, _ steamRoot: URL) -> String { "\(appID) \(steamRoot.path)" }
}

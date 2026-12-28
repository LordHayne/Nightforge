import Foundation

/// Asks the stores for "Discover": anonymously, one request after the other per host, and never while a game runs. A host
/// that says "too many" or turns Nightforge away is left alone for a while; nothing here tries to get past it.
actor DiscoverClient {
    enum Failure: Error, Equatable {
        /// No answer at all: offline, timed out.
        case noAnswer(String)
        /// 403: a browser check, or not welcome.
        case turnedAway
        /// 429, or 503 with a time to come back at.
        case tooMany
        /// Not asked: the host is being left alone after one of the two above.
        case leftAlone
        case status(Int)
        case notUnderstood
        case gameRunning

        var reason: String {
            switch self {
            case .noAnswer(let kind): return "no answer, \(kind)"
            case .turnedAway: return "turned away (403)"
            case .tooMany: return "too many requests"
            case .leftAlone: return "not asked, the host turned a request down before"
            case .status(let code): return "no answer, status \(code)"
            case .notUnderstood: return "answer not understood"
            case .gameRunning: return "not asked, a game is running"
            }
        }
    }

    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// Between two requests to the same host.
    static let spacing: TimeInterval = 1.5
    /// After a 429 without a time of its own; doubled each time in a row, up to `longestPause`.
    static let firstPause: TimeInterval = 60
    static let longestPause: TimeInterval = 3600
    /// After a 403.
    static let pauseWhenTurnedAway: TimeInterval = 3600
    /// The longest a store's own "Retry-After" is taken for.
    static let longestRetryAfter: TimeInterval = 24 * 3600

    nonisolated let now: @Sendable () -> Date
    private let transport: Transport
    private let sleep: @Sendable (TimeInterval) async throws -> Void
    private let gameRunning: @Sendable () async -> Bool
    private var nextSlot: [String: Date] = [:]
    private var pausedUntil: [String: Date] = [:]
    private var refusals: [String: Int] = [:]

    init(gameRunning: @escaping @Sendable () async -> Bool, transport: @escaping Transport = { try await URLSession.unkept.data(for: $0) },
         now: @escaping @Sendable () -> Date = { Date() },
         sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        (self.gameRunning, self.transport, self.now, self.sleep) = (gameRunning, transport, now, sleep)
    }

    /// The answer as JSON. Throws `Failure`, or `CancellationError` when the tab was left meanwhile.
    func json(_ request: URLRequest) async throws -> Any {
        guard let host = request.url?.host, request.url?.scheme == "https" else { throw Failure.notUnderstood }
        try await check(host)
        // The slot is taken before waiting for it, so requests that come together line up.
        let slot = max(now(), nextSlot[host] ?? .distantPast)
        nextSlot[host] = slot.addingTimeInterval(Self.spacing)
        let wait = slot.timeIntervalSince(now())
        if wait > 0 {
            try await sleep(wait)
            try await check(host)  // a game may have started, the request before may have been turned down
        }
        var request = request
        request.timeoutInterval = min(request.timeoutInterval, 15)
        request.httpShouldHandleCookies = false
        let data: Data, response: URLResponse
        do { (data, response) = try await transport(request) } catch {
            try Task.checkCancellation()
            throw Failure.noAnswer(EpicFreeGames.failureKind(error))
        }
        let answer = response as? HTTPURLResponse
        let status = answer?.statusCode ?? 0
        let comeBack = Self.retryAfter(answer?.value(forHTTPHeaderField: "Retry-After"), now: now())
        switch status {
        case 200:
            refusals[host] = nil
            guard let json = try? JSONSerialization.jsonObject(with: data) else { throw Failure.notUnderstood }
            return json
        case 403:
            pause(host, Self.pauseWhenTurnedAway)
            throw Failure.turnedAway
        case _ where status == 429 || (status == 503 && comeBack != nil):
            let before = refusals[host, default: 0]
            refusals[host] = before + 1
            pause(host, comeBack ?? min(Self.firstPause * pow(2, Double(min(before, 10))), Self.longestPause))
            throw Failure.tooMany
        default:
            throw Failure.status(status)
        }
    }

    private func check(_ host: String) async throws {
        try Task.checkCancellation()
        if let until = pausedUntil[host], now() < until { throw Failure.leftAlone }
        if await gameRunning() { throw Failure.gameRunning }
    }

    private func pause(_ host: String, _ time: TimeInterval) {
        pausedUntil[host] = max(pausedUntil[host] ?? .distantPast, now().addingTimeInterval(time))
    }

    /// "120", or a date ("Mon, 28 Dec 2026 12:00:00 GMT"), as seconds from `now`.
    static func retryAfter(_ value: String?, now: Date) -> TimeInterval? {
        guard let value = value?.trimmingCharacters(in: .whitespaces), !value.isEmpty else { return nil }
        if let seconds = TimeInterval(value) { return seconds >= 0 ? min(seconds, longestRetryAfter) : nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: value).map { min(max($0.timeIntervalSince(now), 0), longestRetryAfter) }
    }
}

/// The lists as last read, in the caches folder: one small file per row, store and region, with what a row shows and
/// nothing about the player. macOS may clear it any time.
struct DiscoverCache: Sendable {
    struct Kept: Codable, Equatable {
        var format = DiscoverCache.format
        var asked: Date
        var entries: [DiscoverEntry]
    }

    /// What is read from the answers: a file of another format is asked anew. 2: without games for adults only, with Steam's tags, wide pictures without lettering.
    static let format = 2

    let folder: URL

    static var standard: DiscoverCache {
        .init(folder: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Nightforge/Discover", isDirectory: true))
    }

    static func name(_ source: DiscoverSource, _ region: DiscoverRegion) -> String {
        [source.row.rawValue, source.provider.rawValue, region.country, region.currency, region.steamLanguage]
            .map { $0.filter { $0.isASCII && ($0.isLetter || $0.isNumber) } }.joined(separator: "-")
    }

    func load(_ name: String) -> Kept? {
        (try? Data(contentsOf: folder.appendingPathComponent(name + ".json"))).flatMap { try? JSONDecoder().decode(Kept.self, from: $0) }
            .flatMap { $0.format == Self.format ? $0 : nil }
    }

    func save(_ kept: Kept, _ name: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(kept) { try? data.write(to: folder.appendingPathComponent(name + ".json"), options: .atomic) }
    }
}

/// One store's list for a row: the kept one while it's good, else a new one, else – when the store can't be asked – the kept
/// one for a day, without what has run out.
actor DiscoverLoader {
    struct Answer: Equatable {
        var entries: [DiscoverEntry] = []
        /// When the store was asked; nil without any list.
        var asked: Date?
        /// Why there is no new list. `entries` may still hold the old one.
        var failure: DiscoverClient.Failure?
    }

    /// How long a list still stands in for a store that can't be asked.
    static let standsInFor: TimeInterval = 24 * 3600
    /// A store that failed isn't asked again right away, however often the tab opens.
    static let afterFailure: TimeInterval = 120
    /// A list with a sale or gift that has ended since is asked again early, at most this often.
    static let atMostEvery: TimeInterval = 3600

    private let client: DiscoverClient
    private let cache: DiscoverCache
    private let note: @Sendable (String) -> Void
    private var kept: [String: DiscoverCache.Kept] = [:]
    private var failed: [String: (at: Date, failure: DiscoverClient.Failure)] = [:]

    init(client: DiscoverClient, cache: DiscoverCache = .standard, note: @escaping @Sendable (String) -> Void = { GameLog.note($0) }) {
        (self.client, self.cache, self.note) = (client, cache, note)
    }

    static func needsAsking(_ kept: DiscoverCache.Kept?, lifetime: TimeInterval, now: Date) -> Bool {
        guard let kept else { return true }
        let age = now.timeIntervalSince(kept.asked)
        guard age >= 0, age < lifetime else { return true }
        return age >= atMostEvery && kept.entries.contains { ($0.freeUntil ?? $0.saleEnds).map { $0 <= now } ?? false }
    }

    /// No answer at all is this Mac's network as a rule, and may be over. A store that said no (`DiscoverClient`'s pauses) or that
    /// answered with an error is left alone all the same.
    func forgetNoAnswers() {
        failed = failed.filter { if case .noAnswer = $0.value.failure { return false } else { return true } }
    }

    /// Throws only when the tab was left meanwhile.
    func answer(_ source: DiscoverSource, _ region: DiscoverRegion) async throws -> Answer {
        let name = DiscoverCache.name(source, region)
        if kept[name] == nil { kept[name] = cache.load(name) }
        let now = client.now()
        guard Self.needsAsking(kept[name], lifetime: source.lifetime, now: now) else { return answer(name, source, now) }
        if let last = failed[name], case let ago = now.timeIntervalSince(last.at), ago >= 0, ago < Self.afterFailure {
            return answer(name, source, now, last.failure)
        }
        do {
            let entries = try await source.load(client, region)
            let new = DiscoverCache.Kept(asked: client.now(), entries: entries)
            kept[name] = new
            failed[name] = nil
            cache.save(new, name)
            note("Discover: \(source.row.rawValue), \(source.provider.label): \(entries.count) games")
            return answer(name, source, client.now())
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            let failure = error as? DiscoverClient.Failure ?? .notUnderstood
            // A running game is no fault of the store's: it's asked as soon as the game is over.
            if failure != .gameRunning { failed[name] = (client.now(), failure) }
            note("Discover: \(source.row.rawValue), \(source.provider.label): \(failure.reason)")
            return answer(name, source, client.now(), failure)
        }
    }

    private func answer(_ name: String, _ source: DiscoverSource, _ now: Date, _ failure: DiscoverClient.Failure? = nil) -> Answer {
        guard let kept = kept[name], failure == nil || (0..<Self.standsInFor).contains(now.timeIntervalSince(kept.asked)) else { return Answer(failure: failure) }
        return Answer(entries: kept.entries.compactMap { $0.standing(in: source.row, at: now) }, asked: kept.asked, failure: failure)
    }
}

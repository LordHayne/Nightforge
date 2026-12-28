import Foundation

/// The one place that asks Epic for its free games. The card on Home (`EpicFreeModel`) and "Discover" (`DiscoverSource.epic`)
/// read the same answer, kept in the caches folder for hours. Whoever needs a new one first asks, by its own rules (neither
/// does while a game runs); whoever comes while that request is under way waits for its answer instead of sending another.
actor EpicFreeFeed {
    struct Answer: Equatable, Sendable {
        let data: Data
        let asked: Date

        var json: Any? { try? JSONSerialization.jsonObject(with: data) }
    }

    static let shared = EpicFreeFeed(file: folder.appendingPathComponent("freeGamesPromotions.json"))
    static let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Nightforge/EpicFree", isDirectory: true)

    private let file: URL
    private var latest: Answer?
    private var readFile = false
    private var asking: Task<Answer, Error>?

    init(file: URL) { self.file = file }

    /// The last answer, however old: nothing is asked.
    func kept() -> Answer? {
        if !readFile {
            readFile = true
            if let data = try? Data(contentsOf: file),
               let asked = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate {
                latest = Answer(data: data, asked: asked)
            }
        }
        return latest
    }

    /// The kept answer while it's good (`EpicFreeGames.shouldFetch`), else a new one.
    func answer(now: @escaping @Sendable () -> Date = { Date() }, ask: @escaping @Sendable () async throws -> Data) async throws -> Answer {
        if let kept = kept() {
            let shown = EpicFreeGames.deals(kept.json, now: kept.asked)
            if !EpicFreeGames.shouldFetch(lastFetch: kept.asked, shown: shown, now: now()) { return kept }
        }
        return try await new(now: now, ask: ask)
    }

    /// A new one, or the one under way. Only what is Epic's list is kept.
    func new(now: @escaping @Sendable () -> Date = { Date() }, ask: @escaping @Sendable () async throws -> Data) async throws -> Answer {
        if let asking { return try await asking.value }
        let task = Task {
            let answer = Answer(data: try await ask(), asked: now())
            guard EpicFreeGames.deals(answer.json) != nil else { throw DiscoverClient.Failure.notUnderstood }
            return answer
        }
        asking = task
        defer { asking = nil }
        let answer = try await task.value
        (latest, readFile) = (answer, true)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? answer.data.write(to: file, options: .atomic)
        return answer
    }
}

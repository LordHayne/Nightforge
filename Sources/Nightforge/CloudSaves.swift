import Foundation

/// Whether a game's save has reached the Steam Cloud after a session, from Steam's own record of it
/// (userdata/<account>/<app ID>/remotecache.vdf: one entry per cloud file, `syncstate` 1 when it's
/// in step with the cloud). Only said once Steam has rewritten that record after the game ended.
enum CloudSaves {
    enum State: Equatable {
        /// No cloud record for the game: its saves stay on this Mac.
        case noCloud
        /// Steam hasn't confirmed the files since the game ended.
        case syncing
        /// Every file is in step with the cloud, recorded after the game ended.
        case synced
        /// The store couldn't take the save now (Epic): it stays on this Mac and goes up next time.
        case failed
        /// There is no save, here or in the cloud (Epic): nothing to say about one.
        case nothing
        /// Changed here and in the cloud (GOG, Epic): both stay as they are.
        case conflict

        /// One word for all of a game's save folders: the one the player has to know.
        static func together(_ states: [State]) -> State {
            for state in [State.conflict, .failed, .synced] where states.contains(state) { return state }
            return .nothing
        }
    }

    /// Whose word "Welcome back" waits for about a session's save: Steam's own record of it, the upload
    /// Nightforge starts itself after an Epic or GOG game – or nobody's. Battle.net's games keep their
    /// progress with Blizzard, Nightforge uploads nothing for them and reads no record: "Uploading your
    /// save to Battle.net …" turned for a minute and a half and then said it carries on in the background.
    enum Watch: Equatable { case steamRecord, storeUpload, none }

    static func watch(for provider: Provider) -> Watch {
        switch provider {
        case .steam: return .steamRecord
        case .epic, .gog: return .storeUpload
        case .battlenet: return .none
        }
    }

    /// The game's cloud record, from the account folder that touched it last.
    static func record(appID: Int, steamRoot: URL) -> URL? {
        let userdata = steamRoot.appendingPathComponent("userdata", isDirectory: true)
        let accounts = (try? FileManager.default.contentsOfDirectory(at: userdata, includingPropertiesForKeys: nil)) ?? []
        return accounts
            .map { $0.appendingPathComponent("\(appID)/remotecache.vdf") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .max { modified($0) < modified($1) }
    }

    static func state(appID: Int, steamRoot: URL, endedAt: Date) -> State {
        guard let record = record(appID: appID, steamRoot: steamRoot),
              let cache = VDF.parse(contentsOf: record)?["\(appID)"] else { return .noCloud }
        return state(of: cache, recordedAt: modified(record), endedAt: endedAt)
    }

    /// `cache`: the parsed record; its files are the entries that have a `syncstate`.
    static func state(of cache: VDF, recordedAt: Date, endedAt: Date) -> State {
        let files = (cache.object ?? [:]).values.compactMap { $0["syncstate"]?.string }
        guard !files.isEmpty else { return .noCloud }
        return recordedAt >= endedAt && files.allSatisfy { $0 == "1" } ? .synced : .syncing
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

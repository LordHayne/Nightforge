import Foundation

/// Cover, background and texts for Battle.net's games, from GOG's GamesDB (`gamesdb.gog.com/platforms/battlenet/
/// external_releases/<id>`), the service Nightforge asks for Epic and GOG as well. Only the product's own
/// release ID goes out, nothing of the account. The pictures are kept like the other stores' (ArtworkStore).
enum BattleNetArt {
    /// GamesDB's release ID by the Agent's product code. Looked at on 7.12.2026: the names for WoW, WoW Classic,
    /// Hearthstone and StarCraft II, and Blizzard's title numbers for Diablo III, StarCraft, Warcraft III and
    /// Heroes of the Storm. None for WoW Classic Era (404) and the rest: they keep their tile. Overwatch and
    /// Diablo IV have their Steam twin's pictures.
    static let releases: [String: String] = [
        "wow": "wow", "wow_classic": "wow_classic", "hsb": "hs_beta", "s2": "s2",
        "d3": "17459", "s1": "21297", "w3": "22323", "hero": "1214607983",
    ]

    static func releaseID(code: String) -> String? { releases[code] }

    static func url(code: String) -> URL? {
        releaseID(code: code).flatMap { URL(string: "https://gamesdb.gog.com/platforms/battlenet/external_releases/\($0)") }
    }
}

extension GameInfo {
    /// What GamesDB says of a Battle.net game: its pictures and texts (in English, GamesDB has no other),
    /// developer, genres, release date. nil for what isn't a release of a game.
    static func battleNet(fromGamesDB json: Data, code: String, language: String, now: Date = Date()) -> GameInfo? {
        guard let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let game = object["game"] as? [String: Any] else { return nil }
        var info = GameInfo(language: language, source: GameID.battlenet(code).key, asked: now)
        func text(_ value: Any?) -> String? {
            guard let names = value as? [String: Any] else { return nil }
            let found = (names["*"] as? String) ?? (names["en-US"] as? String)
            return found?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        }
        info.summary = text(game["summary"]).map { summary(HTMLText.plain($0)) }
        info.developers = names(game["developers"])
        info.publishers = names(game["publishers"])
        info.genres = Array(orderedUnique((game["genres"] as? [[String: Any]] ?? []).compactMap { text($0["name"]) }).prefix(4))
        if let date = game["first_release_date"] as? String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
            info.released = formatter.date(from: date)
        }
        info.cover = GOGRelease.image(game["vertical_cover"])
        info.hero = GOGRelease.image(game["background"]) ?? GOGRelease.image(game["horizontal_artwork"])
        return info
    }

    /// Whether a lookup of this game's art is due at all: only the titles GamesDB knows.
    static func asksGamesDB(forBattleNet code: String) -> Bool { BattleNetArt.releaseID(code: code) != nil }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

import AppKit
import Foundation

/// Installing a Blizzard game from Nightforge: the list on the Battle.net card, the page opened in the client, and
/// product.db watched until the download is under way and through. The download itself stays Blizzard's (its terms,
/// its Agent); Nightforge only opens the game's page and shows how far it is.
///
/// What only a live run settles: that `battlenet://<code>` opens the page of a game that isn't installed, with its
/// Install button; that the Agent lists the product with an operation (and `installed` and `playable` still off)
/// while it downloads, which is what the library's card for a download already relies on; how often it writes.
enum BattleNetInstall {
    /// One game the list offers.
    struct Offer: Equatable, Identifiable {
        enum Way: Equatable {
            /// The page in Battle.net for Mac: the player presses Install there.
            case battleNet
            /// Over Steam, on the way that's tried: Steam's free copy (Overwatch has no Mac version).
            case steam(appID: Int)
        }

        let code: String
        let name: String
        let way: Way
        var id: String { code }
    }

    /// The common Mac titles, then Overwatch. Codes and names from BattleNetLibrary.titles; the order is the one a
    /// player looks for them in.
    nonisolated static let order = ["wow", "wow_classic", "hsb", "s2", "d3", "s1", "w3", "hero"]

    nonisolated static var catalog: [Offer] {
        let games = order.compactMap { code -> Offer? in
            guard let title = BattleNetLibrary.titles[code], title.macVersion else { return nil }
            return Offer(code: code, name: title.name, way: .battleNet)
        }
        guard let overwatch = BattleNetLibrary.titles["pro"], let appID = overwatch.steamTwin else { return games }
        return games + [Offer(code: "pro", name: overwatch.name, way: .steam(appID: appID))]
    }

    /// The game's page in the client. WoW's Classic variants have no code of their own: they're on WoW's page.
    nonisolated static func page(code: String) -> URL? {
        guard let title = BattleNetLibrary.titles[code], title.macVersion else { return nil }
        return URL(string: "battlenet://\(title.startCode ?? "WoW")")
    }

    /// What the list shows: not what's installed or on its way already. `onSteam`: Steam's copy of a game is in the
    /// library, installed or not (then Steam's own card is where it's played).
    nonisolated static func offers(installed: Set<String>, steamAppIDs: Set<Int>) -> [Offer] {
        catalog.filter { offer in
            switch offer.way {
            case .battleNet: return !installed.contains(offer.code)
            case .steam(let appID): return !steamAppIDs.contains(appID) && !installed.contains(offer.code)
            }
        }
    }

    // MARK: Watching product.db

    enum Look: Equatable {
        /// Not in the list, or the file can't be read: nothing to say.
        case none
        /// The Agent is downloading it: how far, when it says.
        case downloading(Double?)
        /// Installed and playable, nothing but a background fill (WoW's) under way.
        case ready
    }

    nonisolated static func look(_ installs: [ProductDB.Install]?, code: String) -> Look {
        guard let install = installs?.first(where: { $0.code == code }) else { return .none }
        if install.installed || install.playable {
            return install.operation == .update || install.operation == .repair ? .downloading(fraction(install)) : .ready
        }
        // On its way down for the first time: everything in the list is still 0, the operation alone says so.
        return install.operation == nil ? .none : .downloading(fraction(install))
    }

    nonisolated private static func fraction(_ install: ProductDB.Install) -> Double? {
        install.progress.flatMap { $0 > 0 && $0.isFinite ? min($0, 1) : nil }
    }

    /// What the stage does at a look, given what it saw before.
    enum Step: Equatable {
        case keepWaiting
        /// The download began: the client steps back, Nightforge shows the progress.
        case showProgress(Double?)
        case finished
        /// The client was closed before a download began, and stays closed: the stage ends without a word.
        case clientGone
    }

    /// `seenDownload`: it has been seen downloading in this stage. A game already `ready` at the first look was installed
    /// before: that ends nothing but the stage. `goneLooks`: how many looks in a row found the client not running.
    nonisolated static func step(_ look: Look, seenDownload: Bool, goneLooks: Int) -> Step {
        switch look {
        case .downloading(let fraction): return .showProgress(fraction)
        case .ready: return .finished
        case .none:
            if seenDownload { return .keepWaiting }
            return goneLooks >= clientGoneLooks ? .clientGone : .keepWaiting
        }
    }

    nonisolated static let every = 2.0
    nonisolated static let clientGoneLooks = 30
}

/// Covers for the list, which GamesDB has for the titles in `BattleNetArt.releases`: fetched once, kept on disk.
actor BattleNetCovers {
    static let shared = BattleNetCovers()
    private var memory: [String: NSImage] = [:]

    private static var folder: URL { Engine.supportDir.appendingPathComponent("BattleNet/Covers", isDirectory: true) }

    func cover(code: String) async -> NSImage? {
        if let image = memory[code] { return image }
        let file = Self.folder.appendingPathComponent("\(code).jpg")
        if let data = try? Data(contentsOf: file), let image = NSImage(data: data) {
            memory[code] = image
            return image
        }
        guard let url = BattleNetArt.url(code: code),
              let (answer, _) = try? await URLSession.shared.data(from: url),
              let info = GameInfo.battleNet(fromGamesDB: answer, code: code, language: "english"),
              let picture = info.cover,
              let (data, response) = try? await URLSession.shared.data(from: picture),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count < 8 << 20,
              let image = NSImage(data: data)
        else { return nil }
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        memory[code] = image
        return image
    }
}

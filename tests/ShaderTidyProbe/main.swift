// Prints which shader caches Nightforge would take away on this Mac: tests/ShaderTidyProbe/run.sh. It only reads: it calls
// ShaderTidy.plan, which never deletes, and keeps the book of games in memory.
import Foundation

@main
@MainActor
struct ShaderTidyProbe {
    static func main() {
        guard let userCache = ShaderCaches.darwinUserCache else { exit(1) }
        let places = ShaderTidy.Places(userCache: userCache, dxvk: Engine.dxvkStateCache, book: URL(fileURLWithPath: "/dev/null"),
                                       steamRoot: Engine.steamRoot, bottle: Engine.bottle,
                                       epicInstalled: Legendary.configDir.appendingPathComponent("installed.json"), gogInstalled: GOGStore.installedFile)
        // Steam's games as the app scans them; of Epic's and GOG's the installed ones, from their lists.
        var games = LibraryScanner.scan(bottle: places.bottle).map {
            ShaderTidy.Seen($0, started: started($0.gameID))
        }
        let known = Set(games.map(\.id))
        for app in SteamCatalog.ownedGames(steamRoot: places.steamRoot) where !known.contains(.steam(app.appID)) {
            games.append(.init(id: .steam(app.appID), name: app.name,
                               folder: places.steamRoot.appendingPathComponent("steamapps/common/\(app.installDir)"), place: .absent,
                               started: started(.steam(app.appID))))
        }
        for (list, key, id) in [(places.epicInstalled, "install_path", GameID.epic), (places.gogInstalled, "path", GameID.gog)] {
            let entries = (try? Data(contentsOf: list)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: [String: Any]] } ?? [:]
            for (name, entry) in entries.sorted(by: { $0.key < $1.key }) {
                guard let path = entry[key] as? String else { print("no folder known for \(name)"); continue }
                games.append(.init(id: id(name), name: entry["title"] as? String ?? name, folder: path.hasPrefix("file:") ? URL(string: path)! : URL(fileURLWithPath: path),
                                   place: .here, started: true))
            }
        }
        let rollback = EngineRollback.shared
        let standard = D3DMetalSupply.current(manifest: ComponentStore.localManifest(), componentsRoot: ComponentStore.shared.root)?.version
        let imported = D3DMetalVersions.imported4()
        let inUse = ShaderTidy.versionsInUse(engine: Engine.installedWineNow(), rollback: rollback, standard: standard, session: Engine.launchD3DMetal,
                                             beside: CommandLine.arguments.contains("--four") ? imported : nil, userCache: userCache)
        print("\(games.count) games, \(games.filter { $0.place == .here }.count) here, \(games.filter { $0.place == .away }.count) out of reach")
        print("D3DMetal versions in use: \(inUse?.sorted().joined(separator: ", ") ?? "not known"); imported beside them: \(imported ?? "none")")
        for folder in (try? FileManager.default.contentsOfDirectory(at: userCache.appendingPathComponent(D3DMetalCaches.storeName), includingPropertiesForKeys: nil)) ?? [] {
            print("  \(folder.lastPathComponent): \(megabytes(folder)) MB, last written \(ShaderTidy.lastWritten(in: folder).map { "\($0)" } ?? "not known")")
        }
        for game in games where game.place == .here {
            let found = ShaderTidy.programs(in: game.folder)
            if !found.whole || found.names.isEmpty {
                print("  \(game.name): \(found.names.count) programs\(found.whole ? "" : ", part of it can't be read, so no removed game's caches go"), \(ShaderTidy.kind(of: game.folder))")
            }
        }
        var book: [String: ShaderTidy.Owner] = [:]
        for (days, label) in [(0.0, "now"), (1.0, "in a day"), (8.0, "in eight days")] {
            let steps = ShaderTidy.plan(games, book: &book, places: places, versionsInUse: inUse, now: Date().addingTimeInterval(days * 86_400),
                                        launchPrograms: { ShaderTidy.launchPrograms($0, steamRoot: places.steamRoot) })
            print("\(label):" + (steps.contains { !$0.items.isEmpty } ? "" : " nothing"))
            for step in steps where !step.items.isEmpty {
                print("  \(step.what), \(step.why)")
                for item in step.items { print("    \(megabytes(item)) MB  \(item.path.replacingOccurrences(of: userCache.path, with: "C").replacingOccurrences(of: NSHomeDirectory(), with: "~"))") }
            }
        }
        let gone = book.filter { $0.value.goneSince != nil }
        print("noted as gone: " + (gone.isEmpty ? "none" : gone.map { "\($0.value.name) (\($0.value.programs.joined(separator: ", ")))" }.sorted().joined(separator: ", ")))
    }

    /// Whether Nightforge has started it, from the app's own settings.
    static func started(_ game: GameID) -> Bool {
        CFPreferencesCopyAppValue("shaders.\(game.key)" as CFString, "io.github.lordhayne.nightforge" as CFString) != nil
    }

    static func megabytes(_ url: URL) -> Int64 { ShaderCaches.size([url]) / (1024 * 1024) }
}

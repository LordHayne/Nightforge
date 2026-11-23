import Foundation

/// D3DMetal 4 beside 3.0 (0.4, engine point 1): 3.0 stays every game's, and a game whose profile allows it
/// (`GameProfile.d3dmetal4`) gets a D3DMetal 4 the player imported from Apple's toolkit themselves. Nightforge
/// never hands out a beta: without an import every game starts on 3.0, silently.
///
/// D3DMetal lives in the engine once (Engine.installD3DMetal), for the whole Wine session, Steam's processes
/// included. So the version is part of the session, like Retina mode and msync: a start that wants the other one
/// restarts Steam (LibraryModel.restartParts), and the engine's D3DMetal is swapped while the session is down
/// (Engine.applySessionSettings). A game started straight by Nightforge (Epic, GOG) swaps it only when no session
/// runs; otherwise it starts on the one in the engine, and the log says so.
///
/// D3DMetal 4 brings a Metal 4 backend for DirectX 12, its default on macOS 27; on 26 it falls back to Metal 3.
/// `D3DM_MTL4=0` in a game's environment (GameEnvironment) keeps it on Metal 3 – the switch for a game Metal 4 breaks.
enum D3DMetalVersions {
    enum Backend: String, Equatable {
        case metal3 = "Metal 3"
        case metal4 = "Metal 4"
    }

    /// What a start goes by: the version wanted (nil: the standard one, the engine's as set up) and why.
    struct Pick: Equatable {
        /// An imported D3DMetal 4 ("4.0b3"), or nil for the standard one.
        var version: String?
        var reason: Reason
    }

    enum Reason: Equatable {
        /// The profile doesn't allow D3DMetal 4.
        case notAllowed
        /// Allowed, but no D3DMetal 4 was imported: 3.0, silently.
        case noImport
        /// Allowed and imported.
        case allowed
    }

    /// The major version: "4.0b3" is 4, "3.0" is 3; 0 where it can't be read.
    static func major(_ version: String) -> Int {
        Int(version.prefix { $0.isNumber }) ?? 0
    }

    /// The D3DMetal a start wants: an imported 4 where the profile allows it, the standard one otherwise.
    static func pick(allows: Bool, imported: String?) -> Pick {
        guard allows else { return Pick(version: nil, reason: .notAllowed) }
        guard let imported, major(imported) >= 4 else { return Pick(version: nil, reason: .noImport) }
        return Pick(version: imported, reason: .allowed)
    }

    /// The backend D3DMetal `version` draws with. 3.0 only has Metal 3; 4 takes Metal 4 on macOS 27 and later
    /// unless the game's `D3DM_MTL4` is "0", and falls back to Metal 3 on 26 (field reports; see the measuring list).
    static func backend(version: String, mtl4: String?, macOSMajor: Int) -> Backend {
        guard major(version) >= 4, mtl4 != "0", macOSMajor >= 27 else { return .metal3 }
        return .metal4
    }

    /// The newest imported D3DMetal 4 with its files whole (`folder/Apple/<version>`); nil when there is none.
    static func imported4(in folder: URL = D3DMetalSupply.folder) -> String? {
        let imported = D3DMetalSupply.importedFolder(in: folder)
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: imported.path)) ?? []
        return versions.filter { major($0) >= 4 && D3DMetalSupply.isPlainVersion($0) && !$0.hasPrefix(".") }
            .filter { Engine.d3dMetalPayloadRoot(in: imported.appendingPathComponent($0, isDirectory: true)) != nil }
            .max { $0.compare($1, options: .numeric) == .orderedAscending }
    }

    /// The imported toolkit of `version`, for the engine.
    static func importedPayload(_ version: String, in folder: URL = D3DMetalSupply.folder) -> URL? {
        let dir = D3DMetalSupply.importedFolder(in: folder).appendingPathComponent(version, isDirectory: true)
        return Engine.d3dMetalPayloadRoot(in: dir) != nil ? dir : nil
    }

    /// The standard D3DMetal's files, without downloading: the component as installed, a copy kept from before, or
    /// the chosen import. Nil when the download isn't on this Mac (ensureEngine fetches it then).
    static func standardPayload(_ current: D3DMetalSupply.Current, componentsRoot: URL) -> URL? {
        let dir: URL
        switch current.origin {
        case .kept(let kept), .imported(let kept): dir = kept
        case .download(let component):
            dir = componentsRoot.appendingPathComponent(component.id, isDirectory: true)
                .appendingPathComponent(component.version, isDirectory: true)
            guard (try? String(contentsOf: dir.appendingPathComponent(".sha256"), encoding: .utf8)) == component.sha256 else { return nil }
        }
        return Engine.d3dMetalPayloadRoot(in: dir) != nil ? dir : nil
    }

    /// An import that never takes over from the standard one: a beta, while there is a standard D3DMetal (the
    /// player's answer gives one). It waits beside it for the games that allow it.
    static func staysBeside(_ version: String, standardThere: Bool) -> Bool {
        D3DMetalSupply.isBeta(version) && standardThere
    }

    /// The imports to keep when the older ones go (D3DMetalSupply.pruneImports): the chosen one, and a D3DMetal 4
    /// waiting beside the standard one.
    static func keptImports(chosen: String?, beside: String?) -> Set<String> {
        Set([chosen, beside].compactMap { $0 })
    }

    /// The engine's D3DMetal stamp part ("d3dmetal apple-4.0b3") for `version` (nil: the standard one's label).
    static func label(_ version: String?, standard: String?) -> String {
        version.map { "apple-" + $0 } ?? standard ?? "-"
    }

    /// Whether the engine's D3DMetal has to change for this start: wanted and in the engine differ.
    static func needsSwap(wanted: String?, standard: String?, deployed: String?) -> Bool {
        label(wanted, standard: standard) != (deployed ?? "-")
    }

    /// The start's line in wine.log: which version and which backend, and why.
    static func logLine(game: String, pick: Pick, running: String, backend: Backend, kept: Bool = false) -> String {
        let why: String
        switch pick.reason {
        case .notAllowed: why = "the standard one"
        case .noImport: why = "its profile allows D3DMetal 4, none imported: the standard one"
        case .allowed: why = "its profile allows D3DMetal 4, imported"
        }
        return "D3DMetal for \(game): \(running), \(backend.rawValue) backend (\(why))"
            + (kept ? "; a session runs, so the one in the engine stays" : "")
    }
}

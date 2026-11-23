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

    /// Whether `a` is an older D3DMetal than `b`: the release numbers first ("4.0" < "4.0.1" < "4.1", missing places
    /// count as 0), then a pre-release below its finished release ("4.0b3" < "4.0"), alpha below beta below rc, and
    /// the pre-release's own number ("4.0b2" < "4.0b3"). A plain `.numeric` comparison put "4.0b3" above "4.0" and
    /// "4.0.1" (audit 0.4, DM3). Text it can't read is compared numerically, as before.
    static func isOlder(_ a: String, than b: String) -> Bool {
        guard let x = parts(a), let y = parts(b) else { return a.compare(b, options: .numeric) == .orderedAscending }
        for index in 0..<max(x.release.count, y.release.count) {
            let p = index < x.release.count ? x.release[index] : 0, q = index < y.release.count ? y.release[index] : 0
            if p != q { return p < q }
        }
        switch (x.pre, y.pre) {
        case (nil, nil), (nil, _?): return false
        case (_?, nil): return true
        case let (p?, q?): return p.kind != q.kind ? p.kind < q.kind : p.number < q.number
        }
    }

    /// "4.0.1" → ([4, 0, 1], nil); "4.0b3" → ([4, 0], (beta, 3)); nil for anything else.
    private static func parts(_ version: String) -> (release: [Int], pre: (kind: Int, number: Int)?)? {
        guard let match = version.wholeMatch(of: #/(?i)(\d+(?:\.\d+)*)\s*(?:(alpha|beta|rc|a|b)\s*(\d*))?/#) else { return nil }
        let release = match.1.split(separator: ".").compactMap { Int($0) }
        guard let kindText = match.2 else { return (release, nil) }
        let kind: Int
        switch kindText.lowercased() {
        case "a", "alpha": kind = 0
        case "b", "beta": kind = 1
        default: kind = 2
        }
        return (release, (kind, Int(match.3 ?? "") ?? 0))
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
            .max { isOlder($0, than: $1) }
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

    /// What an imported beta becomes (D3DMetalFlow): it never takes the standard one's place.
    enum BetaImport: Equatable {
        /// A standard D3DMetal is there: the beta waits beside it.
        case beside
        /// A standard D3DMetal is chosen but not in the engine yet (its download failed, say): it is set up first, the
        /// beta waits beside it. Without this the start went on with no D3DMetal at all (audit 0.4, DM2).
        case setUpStandard
        /// None yet, Nightforge's download is on offer: that becomes the standard one, the beta waits beside it.
        case downloadStandard
        /// None, and nothing to download: the finished toolkit has to be imported first.
        case needsFinished
    }

    static func betaImport(standardThere: Bool, inEngine: Bool = true, canDownload: Bool) -> BetaImport {
        standardThere ? (inEngine ? .beside : .setUpStandard) : canDownload ? .downloadStandard : .needsFinished
    }

    /// The D3DMetal a start runs on (nil: the standard one). The session has one D3DMetal: with a Windows game running in
    /// it – or where that can't be told – the start takes the session's, whatever it wanted; otherwise its own.
    static func runsOn(wanted: String?, session: String?, windowsGameRunning: Bool) -> String? {
        windowsGameRunning ? session : wanted
    }

    /// The game's environment for that D3DMetal: "D3DM_MTL4" only counts on D3DMetal 4, and left in for 3.0 it would
    /// restart Steam for nothing between two games on 3.0.
    static func environment(_ environment: [String: String], runsOn version: String?) -> [String: String] {
        guard version.map({ major($0) >= 4 }) != true else { return environment }
        var environment = environment
        environment["D3DM_MTL4"] = nil
        return environment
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

    /// The stamp's D3DMetal part `ensureEngine` writes: the session's import while its files are there, else the
    /// standard one's. What a change of the standard is checked against (D3DMetalFlow.finishD3DMetal): during a session
    /// on D3DMetal 4 the engine keeps that one, and the new standard goes in when the session goes back (audit 0.4, DM1).
    static func sessionLabel(session: String?, sessionImported: Bool, standard: String?) -> String? {
        if let session, sessionImported { return "apple-" + session }
        return standard
    }

    /// Whether the engine's D3DMetal has to change for this start: wanted and in the engine differ.
    static func needsSwap(wanted: String?, standard: String?, deployed: String?) -> Bool {
        label(wanted, standard: standard) != (deployed ?? "-")
    }

    /// After the curtain of a game on D3DMetal 4 (its beta 2 showed nothing more once its window had been covered at
    /// the start): how it looks from outside, without its frames. A game drawing its menu uses far more than
    /// `HangRule.idleCPU` under Wine; one that's quiet and silent may have a picture that stands still. Only a hint for the
    /// log – the frames themselves come with the game test's frame log (GameTest.logsFrames).
    enum AfterCurtain: String, Equatable {
        case works = "works"
        case quiet = "quiet and silent, its picture may stand still"
        case windowGone = "its window is gone"
        case unknown = "can't be told"
    }

    static func afterCurtain(cpuShare: Double?, sound: Bool?, windowShown: Bool) -> AfterCurtain {
        guard windowShown else { return .windowGone }
        guard let cpuShare else { return .unknown }
        return cpuShare >= HangRule.idleCPU || sound == true ? .works : .quiet
    }

    static func afterCurtainLine(game: String, seconds: Int, verdict: AfterCurtain, cpuShare: Double?, sound: Bool?) -> String {
        "D3DMetal 4, \(game) \(seconds) s after the curtain: \(verdict.rawValue) (CPU "
            + (cpuShare.map { "\(Int(($0 * 100).rounded())) %" } ?? "?") + ", sound " + (sound.map { $0 ? "yes" : "no" } ?? "?") + ")"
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

import Foundation

/// Nightforge's frame limit on D3DMetal (wrapper/d3dmetal-pace.m in hide-steam-dock.dylib, docs/ENTWURF-D3DMETAL-FPS.md).
/// Apple's D3DMetal 3.0 has no switch for one; the library has each frame shown no sooner than 1/limit seconds after
/// the last, as DXMT does. It takes hold only where three things agree: the `marker` in the process's environment
/// (Steam's, or a store game's own start), D3DMetal loaded, and the permit written here for this one start.
/// The limit stands in the permit alone: the marker is the same for every D3DMetal game, with a limit or without, so
/// going from one to the next, or to a limit FramePacing learned, restarts no Steam. Where it holds the limit it also
/// counts the frames and writes their rate to wine.log, which FramePacing learns from.
///
/// A game with an anti-cheat or a cheat protection of its own (NextStart.handsOff: Overwatch) gets nothing loaded
/// or changed in its process, and no frame counted there – the user's rule. So it never gets the marker (`Engine.prepareLaunchEnvironment`,
/// `directLaunchEnvironment`), and its start takes the permit away. A Steam that still has the marker from the game
/// before restarts for it; where it can't (another game runs in it), the missing permit keeps the library out.
///
/// The permit is the last start's by Nightforge. A game started past it – in Steam's own window – gets a limit only if
/// it's that same game, the one it last had; a game its own launcher starts again keeps its limit the same way.
enum D3DMetalPace {
    /// The variable that lets the library in, "1" or not there (NIGHTFORGE_PACE_MARKER in wrapper/d3dmetal-pace.h). Only a
    /// start's own decision sets it: from the environment Nightforge was started with it never passes (CleanEnvironment).
    static let marker = "NIGHTFORGE_D3DMETAL_PACE"

    /// Until 20.12.2026 the limit itself was in Steam's environment, under this name of Nightforge's own (no D3DMetal knows it).
    private static let formerVariable = "D3DM_MAX_FPS"

    /// Settings noted while the limit was among them (`Engine.rememberedLaunch`): the marker in its place. The game
    /// then finds them as it wants them, and the variable doesn't come back.
    static func carriedOver(_ environment: [String: String]) -> [String: String] {
        guard let limit = environment[formerVariable] else { return environment }
        var environment = environment
        environment[formerVariable] = nil
        if !limit.isEmpty { environment[marker] = "1" }
        return environment
    }

    static var permitFile: URL { Engine.supportDir.appendingPathComponent("d3dmetal-pace") }

    /// What the permit says, nil for none: the limit and the game's folder as Wine names it ("C:\…", "Z:\Volumes\…").
    static func permit(limit: Int, gameFolder: String, handsOff: Bool, d3dMetal: Bool) -> String? {
        guard !handsOff, d3dMetal, (1...1000).contains(limit), gameFolder.count >= 4,
              gameFolder.dropFirst().first == ":" else { return nil }
        let folder = gameFolder.hasSuffix("\\") ? String(gameFolder.dropLast()) : gameFolder
        return "\(limit)\n\(folder)\n"
    }

    /// Before every start of a Windows game in Nightforge's prefix: the permit for this one, or none.
    static func prepare(limit: Int, installDir: URL, handsOff: Bool, d3dMetal: Bool, file: URL = permitFile) {
        if let text = permit(limit: limit, gameFolder: Engine.windowsPath(of: installDir), handsOff: handsOff, d3dMetal: d3dMetal) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? text.write(to: file, atomically: true, encoding: .utf8)) == nil { try? FileManager.default.removeItem(at: file) }
        } else {
            try? FileManager.default.removeItem(at: file)
        }
    }
}

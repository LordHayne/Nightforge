import Foundation

/// What a game's own words say about a start that failed, where they decide the next way. Trying the
/// ways in order costs a whole start each; the game often says which one it can't be.
enum StartFailure: Equatable {
    /// It won't take a switch Nightforge added (Hogwarts Legacy and -dx11, 9.11.2026): a way without one.
    case refusedSwitch
    /// It needs DirectX 12: D3DMetal, the one way that has it.
    case needsD3D12
    /// It draws with Direct3D 9, which on this way is DXVK's and got no device (`GameLog.direct3D9Failed`):
    /// Wine's own Direct3D, the way that draws it here (Alan Wake, 11.11.2026).
    case needsD3D9

    /// The first thing in a start's crash messages that points to a way; nil when none does.
    static func read(_ messages: [String]) -> StartFailure? {
        messages.lazy.compactMap(reading).first
    }

    private static func reading(_ message: String) -> StartFailure? {
        let text = message.lowercased()
        if text.contains("mutually exclusive"), text.contains("-d3d") { return .refusedSwitch }
        let d3d12 = ["requires directx 12", "requires direct3d 12", "requires d3d12", "d3d12 is required", "dx12 is required",
                     "directx 12 is required", "shader model 6"]
        return d3d12.contains(where: text.contains) ? .needsD3D12 : nil
    }

    /// The first message that names DirectX 12 and no other Direct3D, whatever its language. On a way without DirectX 12
    /// that is the game missing it: Marvel's Guardians of the Galaxy on DXMT, "Kein geeigneter D3D12 Adapter gefunden"
    /// (22.12.2026) – none of the phrases above, so the next way was DXVK, with the same window again. A text that names
    /// DirectX 11 or older too ("a DirectX 11 or 12 graphics card") doesn't say which one is missing.
    static func namesOnlyD3D12(_ messages: [String]) -> String? {
        messages.first { message in
            let text = message.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{a0}", with: "")
            func names(_ version: String) -> Bool { ["directx", "direct3d", "d3d", "dx"].contains { text.contains($0 + version) } }
            return names("12") && !["9", "10", "11"].contains(where: names)
        }
    }

    func answered(by attempt: LaunchAttempt) -> Bool {
        switch self {
        case .refusedSwitch: return attempt.arguments.isEmpty
        case .needsD3D12: return attempt.graphics == .d3dmetal
        case .needsD3D9: return attempt.graphics == .wined3d
        }
    }
}

/// How long a start on a way not proven yet may stand without a picture. No picture means it didn't
/// start: It Takes Two hung at a small window on DXMT and crashed silently on DXVK past its first seconds
/// (9.11.2026), and neither moved on. Nothing happening for this long is a hang; building shaders keeps
/// a processor busy, so that gets longer. What the player is asked doesn't count.
struct PictureWatch {
    enum Step: Equatable { case wait, hung }

    /// Seconds without work, and seconds altogether, on top of the first half minute already watched.
    static let idleLimit: TimeInterval = 90
    static let totalLimit: TimeInterval = 270
    /// Without work for this long right up to its last look, a game stands rather than loads: what the player's "isn't
    /// starting" is judged by (LaunchHealth.endedWithoutPicture), long before `idleLimit` ends it unasked.
    static let idleSeen: TimeInterval = 15
    /// Less of a core than this is nothing going on.
    static let busyShare = 0.05

    private var counted: TimeInterval = 0
    private var idle: TimeInterval = 0
    private var lastCPU: TimeInterval?

    /// The game did no work when it was last seen.
    var idles: Bool { idle >= Self.idleSeen }

    /// A look `span` seconds after the last. `cpu`: the processor time the game's processes have used,
    /// nil when that can't be told. `playerAsked`: a question stands, or the player has a menu open.
    mutating func look(span: TimeInterval, cpu: TimeInterval?, playerAsked: Bool) -> Step {
        defer { lastCPU = cpu ?? lastCPU }
        guard !playerAsked, let cpu else {
            if playerAsked { idle = 0 }
            return .wait
        }
        counted += span
        if let lastCPU { idle = cpu - lastCPU >= Self.busyShare * span ? 0 : idle + span }
        return counted >= Self.totalLimit || idle >= Self.idleLimit ? .hung : .wait
    }

    /// Whether the biggest window ("1512×982") is a picture rather than a splash or a helper's speck.
    static func isPicture(windowSize: String?) -> Bool {
        let parts = (windowSize ?? "").split(separator: "×").compactMap { Int($0) }
        return parts.count == 2 && parts[0] >= 320 && parts[1] >= 200
    }
}

extension LaunchHealth {
    /// What a game's files say to try first, where no profile or report names a layer. A game with
    /// DirectX 12 that nothing can hold to 11 picks for itself, and DXMT and DXVK have no DirectX 12;
    /// one whose files say nothing at all gets the layer that runs both. (Guardians of the Galaxy,
    /// Control and GTA V Enhanced ended on DXMT, 2. and 9.11.2026.)
    static func fromFiles(_ analysis: GameAnalysis, d3dMetal: Bool) -> GraphicsLayer? {
        guard d3dMetal else { return nil }
        // … unless it's a 32-bit game: an old one, whose ways `attempts` puts in Direct3D 9's order.
        if analysis.apis.isEmpty { return analysis.is64Bit == false ? nil : .d3dmetal }
        return analysis.apis.contains(.d3d12) && analysis.preferD3D11Arguments.isEmpty ? .d3dmetal : nil
    }

    /// Whether a game's question on this way may be no choice of the player's: the game can draw with
    /// DirectX 12, this layer has none, and "no suitable adapter" is a question too (Guardians of the
    /// Galaxy, 9.11.2026). Unity's window before the game, where Quit means quit, isn't one of those.
    static func layerCannotDraw(_ analysis: GameAnalysis?, layer: GraphicsLayer) -> Bool {
        guard let analysis, analysis.engine != .unity else { return false }
        return analysis.apis.contains(.d3d12) && layer != .d3dmetal
    }

    /// The line for the log: the ways, the one now, and why that one.
    /// `sortGames`: how many games of its sort stand behind the first way with a picture on this Mac.
    /// `rule`: the way rule that put the first way first (WayRules).
    static func plan(_ name: String, attempts: [LaunchAttempt], index: Int, confirmed: Bool, analysis: GameAnalysis,
                     profile: GameProfile?, hint: GraphicsLayer?, source: String?, sortGames: Int = 0, rule: String? = nil) -> String {
        let way = attempts[index]
        return "Start plan for \(name): \(attempts.map(\.id).joined(separator: ", ")); now \(way.id), "
            + why(way, index: index, confirmed: confirmed, analysis: analysis, profile: profile, hint: hint, source: source,
                  sortGames: sortGames, rule: rule)
    }

    private static func why(_ way: LaunchAttempt, index: Int, confirmed: Bool, analysis: GameAnalysis, profile: GameProfile?,
                            hint: GraphicsLayer?, source: String?, sortGames: Int, rule: String?) -> String {
        if confirmed { return "it has worked on this Mac" }
        if index > 0 { return "the ways before it didn't work" }
        if let profile, profile.graphics == way.graphics {
            return profile.testedOnMac ? "a profile tested on a Mac names it" : "a profile names it, not tested on a Mac"
        }
        if let rule { return "its files match way rule \(rule)" }
        if sortGames > 0 {
            let sort = analysis.kind.generation ?? analysis.kind.engine
            return sortGames == 1 ? "a game of its sort (\(sort)) runs on it on this Mac" : "\(sortGames) games of its sort (\(sort)) run on it on this Mac"
        }
        if hint == way.graphics {
            return source == "pcgw" ? "PCGamingWiki lists only DirectX 12" : "reports name it (\(SourceHint.name(of: source)))"
        }
        if analysis.onlyD3D12 { return "its files show DirectX 12 only" }
        if fromFiles(analysis, d3dMetal: true) == way.graphics {
            return analysis.apis.isEmpty ? "its files show nothing, and D3DMetal runs DirectX 11 and 12"
                : "its files show DirectX 12 and no switch to hold it to 11 is known"
        }
        if analysis.apis.isEmpty, analysis.is64Bit == false { return "its files show nothing, and a 32-bit game mostly draws with DirectX 9" }
        if !way.arguments.isEmpty { return "\(analysis.engine.rawValue) is held to DirectX 11" }
        return "the usual first way for \(analysis.summary.isEmpty ? "this game" : analysis.summary)"
    }
}

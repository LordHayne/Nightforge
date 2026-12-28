import Foundation

/// What a rule reads beside a game's files: facts about the game from the lists Nightforge already keeps, never asked for
/// at a start. `pcgwDirectX`: the DirectX versions PCGamingWiki lists for it where one is 12 (`AGWIndex.directX`, from
/// profiles/pcgw.json) – a fact about the game, not a report of how it ran somewhere.
struct GameFacts: Equatable {
    var pcgwDirectX: [String]?
}

/// One rule "what the files show → the way to start on" (docs/ENTWURF-SMARTER-START.md 7). All its conditions must hold.
/// A condition this Nightforge doesn't know, a value of the wrong kind or a layer it doesn't have keeps the whole rule out:
/// a newer list may say more than this version can read, and half a rule is another rule.
struct WayRule: Equatable {
    /// An engine version as the files give it ("4.26", "2019.4"): major and minor.
    struct Version: Comparable, Equatable {
        var major: Int
        var minor: Int

        init?(_ text: String?) {
            let parts = (text ?? "").split(separator: ".", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), let major = Int(parts[0]), major >= 0,
                  let minor = parts.count > 1 ? Int(parts[1]) : 0, minor >= 0
            else { return nil }
            (self.major, self.minor) = (major, minor)
        }

        static func < (a: Version, b: Version) -> Bool { (a.major, a.minor) < (b.major, b.minor) }
    }

    var id: String
    /// "unreal", "unity", "other" (GameAnalysis.GameEngine).
    var engine: String?
    /// From this engine version on, and below that one; a game whose version isn't known meets neither.
    var engineFrom: Version?
    var engineBelow: Version?
    var apisAll: Set<GameAnalysis.API> = []
    var apisAny: Set<GameAnalysis.API> = []
    var apisNone: Set<GameAnalysis.API> = []
    /// 32 or 64; a game whose program header wasn't read meets neither.
    var bits: Int?
    /// Libraries that must all be there (GameKind.middleware).
    var middleware: [String] = []
    var launcher: String?
    /// Whether the game brings a DirectX 12 program of its own (Control_DX12.exe, GameAnalysis.d3d12Program).
    var d3d12Program: Bool?
    /// PCGamingWiki lists exactly these DirectX versions; …Not: it doesn't list exactly these (unknown counts as not).
    var pcgwDirectX: Set<String>?
    var pcgwDirectXNot: Set<String>?
    /// The way to try first, and ways put at the end of the ladder where it lacks them.
    var first: GraphicsLayer?
    var add: [GraphicsLayer] = []
    /// Exact file names (as written; case is ignored, any folder of the look at the game folder) that must all be there: what a game brings
    /// along that no other condition shows (Unity's Reflex module). No pattern, no path.
    var files: [String] = []
    /// A remedy before the first start: DLLs kept unloaded on the layers in `on` (only `remedyDlls`), and Rosetta's AVX
    /// kept from the game. Every rule that holds adds its remedy; one rule never keeps another out.
    var dllsOff: [String] = []
    var on: [GraphicsLayer] = []
    var noAVX = false

    /// What a rule may ask and do; scripts/build-profiles.py keeps the same lists (tests/test_build_profiles.py compares).
    static let conditions = ["engine", "engineFrom", "engineBelow", "apisAll", "apisAny", "apisNone", "bits", "middleware",
                             "launcher", "d3d12Program", "pcgwDirectX", "pcgwDirectXNot", "files"]
    static let actions = ["first", "add", "dllsOff", "on", "avx"]
    /// The only DLLs a rule may keep unloaded: NVIDIA's interface and upscaler, PhysX's update loader – never a Direct3D,
    /// DXGI or system file.
    static let remedyDlls = ["nvapi", "nvapi64", "nvngx", "physxupdateloader", "physxupdateloader64"]
    static let maxFiles = 8
    static let layers: [GraphicsLayer] = [.dxmt, .dxvk, .d3dmetal, .wined3d]

    /// A rule that picks a way (`first`, `add`), against one that only brings a remedy.
    var picksWay: Bool { first != nil || !add.isEmpty }
    var isRemedy: Bool { !dllsOff.isEmpty || noAVX }

    func holds(for analysis: GameAnalysis, facts: GameFacts) -> Bool {
        if !files.isEmpty {
            // An analysis without the names (kept from before they were recorded, or too many files) can't answer.
            guard let names = analysis.fileNames, files.allSatisfy({ names.contains($0.lowercased()) }) else { return false }
        }
        if let engine, analysis.engine.rawValue != engine { return false }
        let version = Version(analysis.engineVersion)
        if let engineFrom, !(version.map { $0 >= engineFrom } ?? false) { return false }
        if let engineBelow, !(version.map { $0 < engineBelow } ?? false) { return false }
        if !apisAll.isSubset(of: analysis.apis) { return false }
        if !apisAny.isEmpty, apisAny.isDisjoint(with: analysis.apis) { return false }
        if !apisNone.isDisjoint(with: analysis.apis) { return false }
        if let bits, analysis.is64Bit.map({ $0 ? 64 : 32 }) != bits { return false }
        if !Set(middleware).isSubset(of: analysis.middleware) { return false }
        if let launcher, analysis.launcher != launcher { return false }
        if let d3d12Program, (analysis.d3d12Program != nil) != d3d12Program { return false }
        let listed = facts.pcgwDirectX.map(Set.init)
        if let pcgwDirectX, listed != pcgwDirectX { return false }
        if let pcgwDirectXNot, listed == pcgwDirectXNot { return false }
        return true
    }

    /// A rule as the list writes it: `{"id", "when": {…}, "then": {"first", "add"}}`, anything else beside them (`about`,
    /// `measured`) for the people who read the list. Nil for one this Nightforge can't read whole, and for one without a
    /// condition (it would hold for every game) or without a way.
    static func parse(_ object: Any) -> WayRule? {
        guard let entry = object as? [String: Any], let id = entry["id"] as? String, !id.isEmpty, id.count <= 32,
              let when = entry["when"] as? [String: Any], !when.isEmpty, Set(when.keys).isSubset(of: conditions),
              let then = entry["then"] as? [String: Any], !then.isEmpty, Set(then.keys).isSubset(of: actions)
        else { return nil }
        var rule = WayRule(id: id)
        for (key, value) in when {
            switch key {
            case "engine": rule.engine = Read.text(value)
            case "engineFrom": rule.engineFrom = Read.text(value).flatMap(Version.init)
            case "engineBelow": rule.engineBelow = Read.text(value).flatMap(Version.init)
            case "apisAll": rule.apisAll = Read.apis(value) ?? []
            case "apisAny": rule.apisAny = Read.apis(value) ?? []
            case "apisNone": rule.apisNone = Read.apis(value) ?? []
            case "bits": rule.bits = Read.int(value).flatMap { [32, 64].contains($0) ? $0 : nil }
            case "middleware": rule.middleware = Read.texts(value) ?? []
            case "launcher": rule.launcher = Read.text(value)
            case "d3d12Program": rule.d3d12Program = Read.bool(value)
            case "pcgwDirectX": rule.pcgwDirectX = Read.texts(value).map(Set.init)
            case "pcgwDirectXNot": rule.pcgwDirectXNot = Read.texts(value).map(Set.init)
            case "files": rule.files = Read.fileNames(value) ?? []
            default: return nil
            }
            // A value of the wrong kind leaves its condition empty: the rule doesn't count.
            guard rule.reads(key) else { return nil }
        }
        if let first = then["first"] {
            guard let layer = Read.layer(first) else { return nil }
            rule.first = layer
        }
        if let add = then["add"] {
            guard let list = add as? [Any], !list.isEmpty else { return nil }
            let layers = list.compactMap(Read.layer)
            guard layers.count == list.count else { return nil }
            rule.add = layers
        }
        if let off = then["dllsOff"] {
            guard let names = Read.texts(off), names.allSatisfy(remedyDlls.contains) else { return nil }
            rule.dllsOff = names
            // The layers it is for: a remedy that installs nothing and has no layer named would reach every way.
            guard let layers = then["on"] as? [Any], !layers.isEmpty else { return nil }
            let list = layers.compactMap(Read.layer)
            guard list.count == layers.count else { return nil }
            rule.on = list
        } else if then["on"] != nil {
            return nil
        }
        if let avx = then["avx"] {
            // Only "without AVX": the game gets what it gets today where a rule says nothing.
            guard Read.bool(avx) == false else { return nil }
            rule.noAVX = true
        }
        return rule.picksWay || rule.isRemedy ? rule : nil
    }

    /// Whether the condition named `key` came through parsing.
    private func reads(_ key: String) -> Bool {
        switch key {
        case "engine": return engine != nil
        case "engineFrom": return engineFrom != nil
        case "engineBelow": return engineBelow != nil
        case "apisAll": return !apisAll.isEmpty
        case "apisAny": return !apisAny.isEmpty
        case "apisNone": return !apisNone.isEmpty
        case "bits": return bits != nil
        case "middleware": return !middleware.isEmpty
        case "launcher": return launcher != nil
        case "d3d12Program": return d3d12Program != nil
        case "pcgwDirectX": return pcgwDirectX?.isEmpty == false
        case "pcgwDirectXNot": return pcgwDirectXNot?.isEmpty == false
        case "files": return !files.isEmpty
        default: return false
        }
    }

    /// JSON values by kind: JSONSerialization hands out numbers and booleans alike as NSNumber.
    private enum Read {
        static func text(_ value: Any) -> String? {
            (value as? String).flatMap { !$0.isEmpty && $0.count <= 64 ? $0 : nil }
        }

        static func texts(_ value: Any) -> [String]? {
            guard let list = value as? [Any], !list.isEmpty else { return nil }
            let texts = list.compactMap(text)
            return texts.count == list.count ? texts : nil
        }

        /// Up to `maxFiles` plain file names: no folder, no pattern.
        static func fileNames(_ value: Any) -> [String]? {
            guard let names = texts(value), names.count <= WayRule.maxFiles,
                  names.allSatisfy({ name in !name.contains(where: { "/\\*?[]".contains($0) }) })
            else { return nil }
            return names
        }

        static func bool(_ value: Any) -> Bool? {
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
            return number.boolValue
        }

        static func int(_ value: Any) -> Int? {
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue == number.doubleValue.rounded(), abs(number.doubleValue) < 1_000_000
            else { return nil }
            return number.intValue
        }

        static func apis(_ value: Any) -> Set<GameAnalysis.API>? {
            guard let names = texts(value) else { return nil }
            let apis = names.compactMap(GameAnalysis.API.init(rawValue:))
            return apis.count == names.count ? Set(apis) : nil
        }

        static func layer(_ value: Any) -> GraphicsLayer? {
            text(value).flatMap(GraphicsLayer.init(rawValue:)).flatMap { WayRule.layers.contains($0) ? $0 : nil }
        }
    }
}

/// The way rules in use: profiles/way-rules.json as the app brings it, or as the signed profile list brings it newer
/// (`wayRules`, built by scripts/build-profiles.py), or the ones built in when neither can be read. Measured against
/// tests/StartGuessTest before they go out; at the player's no scripting, no learning across Macs, nothing sent anywhere.
struct WayRules: Equatable {
    enum Origin: String {
        /// The signed profile list, online or kept.
        case list
        /// The app's own copy (Contents/Resources/way-rules.json).
        case app
        case builtIn = "built in"
    }

    static let supportedFormat = 1
    /// When the rules last changed (`date -u`, ISO 8601): the newer of two copies wins.
    var changed: String
    var rules: [WayRule]
    var origin: Origin

    /// The first rule that holds for the game and can be followed here: one that names D3DMetal first only where the
    /// engine has it. Nil: no rule speaks for it.
    func match(_ analysis: GameAnalysis, facts: GameFacts, d3dMetal: Bool) -> WayRule? {
        rules.first { rule in rule.picksWay && rule.holds(for: analysis, facts: facts) && (rule.first != .d3dmetal || d3dMetal) }
    }

    /// The rules that bring a remedy before the first start and hold for the game: all of them, in the list's order.
    func remedies(_ analysis: GameAnalysis, facts: GameFacts) -> [WayRule] {
        rules.filter { $0.isRemedy && $0.holds(for: analysis, facts: facts) }
    }

    /// A way-rules.json document. Nil when it isn't one, or is of a format newer than this Nightforge reads: then the
    /// next copy serves (`pick`). A rule it can't read costs only itself.
    static func decode(_ data: Data, origin: Origin) -> WayRules? {
        (try? JSONSerialization.jsonObject(with: data)).flatMap { document($0, origin: origin) }
    }

    /// The `wayRules` of a profile list; nil when it has none (a list from before 0.4) or one this Nightforge can't read.
    static func inProfileList(_ data: Data) -> WayRules? {
        guard let list = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let rules = list["wayRules"] else { return nil }
        return document(rules, origin: .list)
    }

    static func document(_ object: Any, origin: Origin) -> WayRules? {
        guard let document = object as? [String: Any],
              let format = document["formatVersion"] as? NSNumber, CFGetTypeID(format) != CFBooleanGetTypeID(),
              format.doubleValue == format.doubleValue.rounded(), (1...supportedFormat).contains(format.intValue),
              let changed = document["changed"] as? String, isStamp(changed),
              let rules = document["rules"] as? [Any]
        else { return nil }
        return WayRules(changed: changed, rules: rules.compactMap(WayRule.parse), origin: origin)
    }

    /// "2026-12-13T14:05:00Z", as `date -u +%Y-%m-%dT%H:%M:%SZ` writes it: two of them compare as text.
    static func isStamp(_ text: String) -> Bool {
        text.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$", options: .regularExpression) != nil
    }

    /// The rules to use: the newer of the signed list's and the app's own (the list's when both changed at once), the built-in
    /// ones only when neither is there. A list without rules is a list from before them, not a list that wants none: an empty
    /// `rules` in it is that.
    static func pick(list: WayRules?, app: WayRules?) -> WayRules {
        switch (list, app) {
        case let (list?, app?): return app.changed > list.changed ? app : list
        case let (list?, nil): return list
        case let (nil, app?): return app
        case (nil, nil): return builtIn
        }
    }

    /// The app's own copy, read once.
    static let inApp: WayRules? = Bundle.main.url(forResource: "way-rules", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }.flatMap { decode($0, origin: .app) }

    /// The rules for a game: none for one whose way never changes by itself – an anti-cheat or a cheat protection of its
    /// own (`locked`). Such a game keeps the ways it had before rules came: the user's rule that nothing about it changes
    /// by itself, and the rules were measured on games without one.
    static func forGame(_ rules: WayRules, locked: Bool) -> WayRules? {
        locked ? nil : rules
    }

    /// Whether a game's way never changes by itself, as NextStart.handsOff has it, from what is read already: its profile's
    /// anti-cheat or cheat protection of its own, a block, and the anti-cheat its files showed (GameAnalysis.antiCheat, the
    /// same look as GameAnalysis.hasAntiCheatFiles) – without looking through the game folder once more.
    static func locked(_ analysis: GameAnalysis, profile: GameProfile?, blocked: Bool) -> Bool {
        profile?.ownAntiCheat == true || profile?.antiCheat != nil || profile?.antiCheatOnline != nil || blocked
            || !analysis.antiCheat.isEmpty
    }

    /// R1, R2b and the Reflex rule, for an app whose own copy can't be read and whose list brings none
    /// (docs/ENTWURF-SMARTER-START.md 2.4). R3 is part of the ladder itself (LaunchHealth.attempts).
    static let builtIn = WayRules(changed: "2026-12-21T18:15:56Z", rules: [
        WayRule(id: "R1", engine: "unreal", engineFrom: WayRule.Version("4.26"), apisAll: [.d3d12], first: .d3dmetal),
        WayRule(id: "R2b", engine: "other", apisAll: [.d3d11, .d3d12], d3d12Program: false, pcgwDirectXNot: ["12"], first: .dxmt),
        WayRule(id: "reflex-module", files: ["GfxPluginNVIDIAReflex.dll"], dllsOff: ["nvapi64", "nvngx"], on: [.dxmt, .dxvk]),
    ], origin: .builtIn)
}

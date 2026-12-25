import Foundation

/// All that decides how a game starts, as one value: the graphics layer, the arguments, the DLLs it
/// gets or doesn't, the runtimes set up for it. It comes together from the ladder's way, the profile and
/// what earlier starts taught (LaunchHealth, LearnedFixes, Engine.gameDllOverrides), once per start
/// (LibraryModel.launch), and is what the start is made of and what it is recorded with (StartEvidence):
/// the prefix's settings for the game's programs, its arguments and Rosetta's AVX are read from it, so
/// that what worked can be told from what was only tried (docs/ENTWURF-STARTREZEPT.md 3.3, step E1).
struct StartRecipe: Codable, Equatable {
    var graphics: String
    var arguments: [String]
    var dllOverrides: [String: String]
    var runtimes: [String]
    /// Rosetta's AVX is offered to the game.
    var avx: Bool
    var windowsVersion: String?
    /// The rules of the diagnosis table whose remedies it carries ("nvidia-interface"), in the order they
    /// came: what sets it apart from its way's and its profile's own. nil where there are none, and in
    /// every line recorded before 14.11.2026.
    var steps: [String]?

    /// The recipe of a start on `layer`. `arguments`: the way's own and the switch past the game's
    /// launcher window; the profile's go before them where they belong to this layer – the order the game
    /// gets them in (Launcher.launch). Lines recorded before 14.11.2026 have the profile's last (`startsLike`).
    static func of(layer: GraphicsLayer, arguments: [String], profile: GameProfile?, learnedRuntimes: [String],
                   avx: Bool, d3dMetalEngine: Bool) -> StartRecipe {
        StartRecipe(graphics: layer.rawValue,
                    arguments: (profile?.arguments(on: layer) ?? []) + arguments,
                    dllOverrides: Engine.gameDllOverrides(layer, profile: profile, d3dMetalEngine: d3dMetalEngine),
                    runtimes: Array(Set((profile?.winetricks ?? []) + learnedRuntimes)).sorted(),
                    avx: avx,
                    windowsVersion: profile?.windowsVersion)
    }

    /// The recipe of a start on `way` with what the diagnosis has taught about the game (`learned`).
    /// `launcherSwitch`: the switch past the game's own launcher window (ProgramText.launcherSwitch), which
    /// goes with every start and isn't part of the way. What was learned goes over the profile's and the
    /// layer's DLLs: it answers a failure seen in this game on this Mac.
    /// `ahead`: the remedies the way rules bring before the first start (`StartRecipe.ahead`).
    static func of(way: LaunchAttempt, learned: Learned, profile: GameProfile?, launcherSwitch: String? = nil,
                   d3dMetalEngine: Bool, ahead: Ahead = Ahead()) -> StartRecipe {
        var recipe = of(layer: way.graphics, arguments: pastLauncher(way.arguments, switch: launcherSwitch), profile: profile,
                        learnedRuntimes: learned.runtimes,
                        avx: profile?.avx != false && !learned.noAVX && !ahead.noAVX, d3dMetalEngine: d3dMetalEngine)
        for dll in learned.dllsOff(on: way.graphics) { recipe.dllOverrides[dll] = "" }
        for dll in ahead.dllsOff { recipe.dllOverrides[dll] = "" }
        recipe.steps = learned.steps.isEmpty ? nil : learned.steps
        return recipe
    }

    /// What the way rules (profiles/way-rules.json, the signed list's or the app's own) and the app's own remedy (`appleNVAPI`)
    /// change about a start before any failure showed it: the DLLs kept unloaded, Rosetta's AVX kept from the game, which
    /// rules asked and for which file.
    struct Ahead: Equatable {
        struct Applied: Equatable {
            var rule: String
            var files: [String]
            var dllsOff: [String]
            var noAVX: Bool
        }

        var applied: [Applied] = []
        var dllsOff: [String] { applied.reduce(into: [String]()) { list, rule in list += rule.dllsOff.filter { !list.contains($0) } } }
        var noAVX: Bool { applied.contains(where: \.noAVX) }

        /// For the log, one line per rule: "My Time at Sandrock brings GfxPluginNVIDIAReflex.dll (rule reflex-module): nvapi64,
        /// nvngx stay unloaded on dxmt"; the app's own remedy as "OxyRail keeps D3DMetal's NVIDIA libraries out (remedy apple-nvapi): …".
        /// Nothing for a rule whose remedy the game's lessons carry already (`learned`).
        func lines(game: String, layer: GraphicsLayer, learned: Learned) -> [String] {
            let known = Set(learned.dllsOff(on: layer))
            return applied.compactMap { rule in
                let missing = rule.dllsOff.filter { !known.contains($0) }
                let avx = rule.noAVX && !learned.noAVX
                guard !missing.isEmpty || avx else { return nil }
                let effects = (missing.isEmpty ? [] : [missing.joined(separator: ", ") + " stay unloaded on \(layer.rawValue)"])
                    + (avx ? ["Rosetta's AVX stays off"] : [])
                if rule.rule == StartRecipe.appleNVAPI.id {
                    return "\(game) keeps D3DMetal's NVIDIA libraries out (remedy \(rule.rule)): " + effects.joined(separator: "; ")
                }
                let what = rule.files.isEmpty ? "matches" : "brings " + rule.files.joined(separator: ", ")
                return "\(game) \(what) (rule \(rule.rule)): " + effects.joined(separator: "; ")
            }
        }
    }

    /// Apple's nvapi64 and nvngx stay out of every start on DXMT and DXVK under winecx (21.12.2026). They are D3DMetal's:
    /// winecx carries them as its builtins (installD3DMetal; Engine.layerOverrides names them only for D3DMetal), and with no
    /// word about them Wine takes the builtin before DXMT's copy in system32. Without D3DMetal running they have nothing to
    /// answer them: every logged start on DXMT or DXVK whose game loaded them ended without a picture (My Time at Sandrock 3,
    /// Counter-Strike 2 2: a jump to 0, the crash reporter), 22 starts of 10 games that didn't load them ran without such an
    /// end, none ran with them loaded. They take nothing away there: DXMT's own NVIDIA extension needs DXMT_ENABLE_NVEXT, which
    /// Nightforge doesn't set, and Apple's DLSS works only on D3DMetal. A game without nvapi64 takes the card for one without
    /// NVIDIA's interface, as under Proton by default.
    /// Not a rule of the way-rules list: it holds for every game, and the list takes no rule without a condition on purpose
    /// (WayRule.parse); what it answers is the engine's own make-up, which the list can't name. Not on Gcenx's engine: there
    /// DXMT's own nvapi64 and nvngx are the builtins (installGraphics) and D3DMetal isn't in it. D3DMetal and WineD3D keep
    /// what they have. It passes the same bars as the rules (`ahead`): no anti-cheat, the profile first, a proven way untouched.
    static let appleNVAPI = WayRule(id: "apple-nvapi", dllsOff: ["nvapi64", "nvngx"], on: [.dxmt, .dxvk])

    /// The remedies the app gives on its own, before the rules (`ahead`): Apple's nvapi64 where it is the builtin.
    static func ownRemedies(d3dMetalEngine: Bool) -> [WayRule] {
        d3dMetalEngine ? [appleNVAPI] : []
    }

    /// The remedies of the way rules that hold for the game (`rules`, from WayRules.remedies) on this start, after the app's
    /// own (`ownRemedies`: Apple's nvapi64 under winecx, `d3dMetalEngine`): the one place that decides; the recipe, the record
    /// and the log all follow it. A rule's DLLs only on the layers it names (`on`; D3DMetal only where a rule says so); never
    /// for a game that is handsOff (anti-cheat); never against a profile that names one of its DLLs or says anything about AVX;
    /// and never for a way that ran here (`proven`) unless its recorded recipe has the remedy already – what carries isn't
    /// touched. `provenRecipe`: the recipe it was proven with, nil where none is on record.
    static func ahead(rules: [WayRule], layer: GraphicsLayer, d3dMetalEngine: Bool, handsOff: Bool, profile: GameProfile?,
                      proven: Bool, provenRecipe: StartRecipe?) -> Ahead {
        guard !handsOff else { return Ahead() }
        let named = (profile?.dllOverrides ?? [:]).keys.map(Learned.dllName)
        var ahead = Ahead()
        for rule in ownRemedies(d3dMetalEngine: d3dMetalEngine) + rules where rule.isRemedy {
            if !rule.dllsOff.isEmpty {
                guard rule.on.contains(layer), !rule.dllsOff.contains(where: named.contains) else { continue }
            }
            if rule.noAVX, profile?.avx != nil { continue }
            if proven {
                guard let provenRecipe, rule.dllsOff.allSatisfy({ provenRecipe.dllOverrides[$0] == "" }),
                      !rule.noAVX || !provenRecipe.avx else { continue }
            }
            ahead.applied.append(Ahead.Applied(rule: rule.id, files: rule.files, dllsOff: rule.dllsOff, noAVX: rule.noAVX))
        }
        return ahead
    }

    /// A start's arguments with the switch past the game's own launcher window, once: straight into the
    /// game, as on a console (Guardians of the Galaxy, 9.11.2026). Not part of the way.
    static func pastLauncher(_ arguments: [String], switch launcherSwitch: String?) -> [String] {
        guard let launcherSwitch, !arguments.contains(where: { $0.caseInsensitiveCompare(launcherSwitch) == .orderedSame }) else { return arguments }
        return arguments + [launcherSwitch]
    }

    /// The same start, whatever led to it: all that reaches Wine, not which rule asked for it (`steps`).
    /// The arguments count whatever their order: the profile's stood behind the way's in the record up to
    /// 14.11.2026 and stand before them since, as the game gets them – the same start both times.
    func startsLike(_ other: StartRecipe) -> Bool {
        graphics == other.graphics && arguments.sorted() == other.arguments.sorted() && dllOverrides == other.dllOverrides
            && Set(runtimes) == Set(other.runtimes) && avx == other.avx && windowsVersion == other.windowsVersion
    }

    /// What the diagnosis has changed about a game's starts, kept with the game (LearnedFixes.learned): the
    /// part of its recipe that is neither its way's nor its profile's. Every entry answers a failure the
    /// table knows (StartDiagnosis.rules) – nothing gets in here by a guess. Runtimes and the AVX hint have
    /// been learned this way since 0.2; DLLs kept unloaded and the rules' names are step E's.
    struct Learned: Codable, Equatable {
        /// DLLs that stay unloaded: lower case, without ".dll".
        var dllsOff: [String] = []
        /// winetricks verbs (and GameLog.wineMono).
        var runtimes: [String] = []
        var noAVX = false
        /// The rules that asked for a change, each once, in the order they came.
        var steps: [String] = []

        /// The DLLs kept unloaded on `layer`. On D3DMetal nvapi64 and nvngx stay as the layer has them when only the
        /// Reflex rule (an unproven remedy, tried on DXMT and DXVK) asked for them off: the way that carried the game
        /// must not be changed by a guess. Where "nvidia-interface" asked too, they stay off everywhere.
        func dllsOff(on layer: GraphicsLayer) -> [String] {
            guard layer == .d3dmetal, steps.contains(StartDiagnosis.reflexRule), !steps.contains("nvidia-interface") else { return dllsOff }
            return dllsOff.filter { !["nvapi64", "nvngx"].contains($0) }
        }

        /// With what `remedy` asks for, noted as `rule`'s. nil when the remedy isn't a change to the recipe
        /// on the same way – another layer, other arguments and the next way are the ladder's
        /// (NextStart.way), a root needs the player's OK – or when it changes nothing: it's all in already.
        /// A Direct3D DLL is never switched off here: which copy of those loads is the way's.
        func applying(_ remedy: StartRemedy, rule: String) -> Learned? {
            var changed = self
            switch remedy {
            case .dllsOff(let dlls):
                for dll in dlls.map(Self.dllName) where !dll.isEmpty && !StartDiagnosis.graphicsModules.contains(dll + ".dll")
                    && !changed.dllsOff.contains(dll) {
                    changed.dllsOff.append(dll)
                }
            case .runtimes(let verbs):
                for verb in verbs where !verb.isEmpty && !changed.runtimes.contains(verb) { changed.runtimes.append(verb) }
            case .noAVX:
                changed.noAVX = true
            case .dropArguments, .layer, .nextLayer, .trustRoot, .nextWay:
                return nil
            }
            guard changed != self else { return nil }
            if !changed.steps.contains(rule) { changed.steps.append(rule) }
            return changed
        }

        /// The same with Rosetta's AVX hint back on; nil when it wasn't off. For a game that says it needs it (AVXNeed), and
        /// at the ladder's end (`withAVXBack(after:withoutAVX:)`).
        var withAVXBack: Learned? {
            guard noAVX else { return nil }
            var changed = self
            changed.noAVX = false
            changed.steps.removeAll { $0 == StartDiagnosis.illegalInstructionRule }
            return changed
        }

        /// `withAVXBack` for a Play that ends with no way left to try: only once every way it started on (`started`) had a start
        /// without the hint too (`withoutAVX`) – it didn't help then, and no later start should lack it. Learned on the ladder's
        /// last way it stays off instead: the ways before it had theirs with AVX only, and the next Play begins with them. Back
        /// on at once, every Play would go the same round, and a first way that runs without AVX never be reached.
        func withAVXBack(after started: [String], withoutAVX: Set<String>) -> Learned? {
            started.allSatisfy(withoutAVX.contains) ? withAVXBack : nil
        }

        /// For the log: "DLLs off nvapi64, nvngx; runtimes vcrun2019; without AVX (nvidia-interface, missing-runtime)".
        var summary: String {
            var parts: [String] = []
            if !dllsOff.isEmpty { parts.append("DLLs off " + dllsOff.joined(separator: ", ")) }
            if !runtimes.isEmpty { parts.append("runtimes " + runtimes.joined(separator: ", ")) }
            if noAVX { parts.append("without AVX") }
            return parts.joined(separator: "; ") + (steps.isEmpty ? "" : " (" + steps.joined(separator: ", ") + ")")
        }

        /// "NVAPI64.dll" → "nvapi64": a DLL as Wine's overrides name it.
        static func dllName(_ name: String) -> String {
            let lower = name.lowercased()
            return lower.hasSuffix(".dll") ? String(lower.dropLast(4)) : lower
        }
    }
}

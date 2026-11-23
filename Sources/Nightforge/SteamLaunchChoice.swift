import Foundation

/// Which of a Steam game's launch options starts it (docs/ENTWURF-STEAM-PAD.md section 4, point 4). Thomas' decision of
/// 23.11.2026, 19:37: no question before a start – Steam's first option starts as always; another one is chosen on the
/// game's page, with the pad, and the next start takes it without Steam's question. The choice stays per game and Steam.
///
/// Only ways Steam's own files and Nightforge's starts prove go into the list (docs/ENTWURF-STEAM-PAD.md, section 6):
/// - Steam's first option: `-applaunch` starts it without asking, in the Windows Steam with several options too (Black Myth:
///   Wukong Benchmark Tool, two options, 7 starts, no ShowLaunchOption in console_log, 22.–23.11.2026).
/// - An option whose type no other offered option has: steam://launch/<id>/<Type> (SteamProgram.types; Drawful 2's Option2 in
///   Steam for Mac without a question, 8.11.2026).
/// - The first option's program with more arguments after its own: `-applaunch` with those (Steam puts -applaunch's arguments
///   after the default option's, SteamCatalog.antiCheatOffArguments; 7 Days to Die's -forceeac off, every Nightforge argument).
/// Not in the list, as nothing proves a way without Steam's question: another program under a type others share or under
/// "default", "none" or none (Drawful 2's two Megapicker options share Option1). The page lists what it can start; with fewer
/// than two left, it offers no choice and Steam's first starts as before.
enum SteamLaunchChoice {
    /// Whose appinfo and whose way: the Windows Steam in Wine, or Steam for Mac.
    enum Steam: String { case windows, mac }

    enum Way: Equatable {
        /// Steam's first option, the way every start without a choice goes.
        case first
        /// steam://launch/<id>/<Type>, in Steam's spelling ("Option1"). Steam passes no arguments this way.
        case type(String)
        /// -applaunch with these after it: the first option's program and arguments, and these.
        case firstWith([String])
    }

    struct Choice: Equatable, Identifiable {
        let entry: SteamCatalog.LaunchEntry
        let way: Way
        var id: String { SteamLaunchChoice.key(entry) }
    }

    /// What Steam offers: the options for this system (SteamCatalog) that aren't only for a beta branch.
    static func offered(_ entries: [SteamCatalog.LaunchEntry]) -> [SteamCatalog.LaunchEntry] {
        entries.filter { $0.betaKey.isEmpty }
    }

    /// The options Nightforge can start without Steam's question, in Steam's order; empty when fewer than two are left, or
    /// when one has a condition Nightforge doesn't weigh (a DLC, a processor architecture, VR): then it isn't known which
    /// ones Steam would offer at all.
    static func choices(_ entries: [SteamCatalog.LaunchEntry]) -> [Choice] {
        let offered = offered(entries)
        guard offered.count > 1, !offered.contains(where: \.conditional) else { return [] }
        var list: [Choice] = []
        for (index, entry) in offered.enumerated() {
            guard let way = way(index, in: offered), !list.contains(where: { $0.way == way }) else { continue }
            list.append(Choice(entry: entry, way: way))
        }
        return list.count > 1 ? list : []
    }

    /// How the option at `index` of `offered` starts without a question; nil when nothing proves a way.
    static func way(_ index: Int, in offered: [SteamCatalog.LaunchEntry]) -> Way? {
        guard offered.indices.contains(index), let first = offered.first else { return nil }
        if index == 0 { return .first }
        let option = offered[index]
        let type = option.type.lowercased()
        if let name = SteamProgram.types[type], offered.filter({ $0.type.lowercased() == type }).count == 1 {
            return .type(name)
        }
        guard option.starts(first.executable), plain(option.workingDir) == plain(first.workingDir),
              let base = words(first.arguments), let own = words(option.arguments), own.starts(with: base) else { return nil }
        let extra = Array(own.dropFirst(base.count))
        return extra.isEmpty ? .first : .firstWith(extra)
    }

    /// Arguments as Steam's appinfo has them, split at spaces; nil for quotes, which this split would get wrong.
    private static func words(_ text: String) -> [String]? {
        guard !text.contains("\"") else { return nil }
        return text.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
    }

    private static func plain(_ path: String) -> String {
        var text = path.replacingOccurrences(of: "\\", with: "/").lowercased()
        while text.hasPrefix("./") { text.removeFirst(2) }
        while text.hasSuffix("/") { text.removeLast() }
        return text == "." ? "" : text
    }

    /// Nightforge itself steers the start already: a program picked in the game's options or by its profile, the profile's
    /// arguments, or a launch option without anti-cheat (SteamCatalog.antiCheatOff). Then the page shows no choice, and one
    /// made before doesn't count (SteamProgram.route has the start).
    static func steered(_ entries: [SteamCatalog.LaunchEntry], program: String, profileExecutable: String?,
                        profileArguments: [String]) -> Bool {
        !program.isEmpty || profileExecutable != nil || !profileArguments.isEmpty || SteamCatalog.antiCheatOff(offered(entries)) != nil
    }

    /// Whether a choice is kept: Steam's first is the start without a choice, so it's kept as none.
    static func keepsChoice(_ choice: Choice) -> Bool { choice.way != .first }

    /// The choice on file among today's, or nil.
    static func pick(_ choices: [Choice], remembered: Remembered?) -> Choice? {
        guard let remembered else { return nil }
        return choices.first { $0.id == remembered.option }
    }

    /// The way this start goes: the one on file, if it's still offered and nothing steers the start; nil otherwise, and the
    /// start goes as it would without a choice.
    static func wayForStart(_ entries: [SteamCatalog.LaunchEntry], steered: Bool, remembered: Remembered?) -> Way? {
        guard !steered else { return nil }
        return pick(choices(entries), remembered: remembered)?.way
    }

    /// A start that brings arguments of its own – the profile's for the graphics layer, the way's, anti-cheat's off switch, the
    /// player's – can't go by the chosen option's type: steam://launch/<id>/<type> passes none (audit 0.4, SP2). It goes the
    /// way it would without a choice then; the reason, for the log, or nil when the way stays.
    static func keepsArguments(_ way: Way?, arguments: [String]) -> (way: Way?, dropped: String?) {
        guard case .type(let type)? = way, !arguments.isEmpty else { return (way, nil) }
        return (nil, type)
    }

    /// The programs, by file name, when the option of `type` starts another one than Steam's first: the graphics way was
    /// picked for the first, so a start by the type may draw with one that doesn't fit (a measuring point, ENTWURF-STEAM-PAD).
    /// Nil when it's the same program or the option isn't found.
    static func otherProgram(type: String, in entries: [SteamCatalog.LaunchEntry]) -> (chosen: String, first: String)? {
        let offered = offered(entries)
        guard let first = offered.first,
              let option = offered.first(where: { SteamProgram.types[$0.type.lowercased()] == type }),
              !option.starts(first.executable) else { return nil }
        let name = { (path: String) in (path.replacingOccurrences(of: "\\", with: "/") as NSString).lastPathComponent }
        return (name(option.executable), name(first.executable))
    }

    /// The option's name in the sheet: Steam's own in the language Nightforge speaks, its English one, or the game's name
    /// (Steam's "Play <game>" for an option without one).
    static func label(_ entry: SteamCatalog.LaunchEntry, game: String, german: Bool) -> String {
        let named = german ? entry.descriptions["german"] : nil
        let text = (named ?? entry.description).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? game : text
    }

    // MARK: - The choice on file

    /// One choice per game and Steam: the option by what makes it that option, and its name for the game's page.
    struct Remembered: Equatable {
        let option: String
        let label: String
    }

    /// UserDefaults: "windows:442070" → [option, label].
    static let memoryKey = "steam.launchChoices"

    /// What makes an option that option: its program, its arguments and its type. Not its place in Steam's list.
    static func key(_ entry: SteamCatalog.LaunchEntry) -> String {
        [plain(entry.executable), entry.arguments, entry.type.lowercased()].joined(separator: "\u{1F}")
    }

    private static func slot(_ appID: Int, _ steam: Steam) -> String { "\(steam.rawValue):\(appID)" }

    static func remembered(appID: Int, steam: Steam, defaults: UserDefaults = .standard) -> Remembered? {
        guard let pair = (defaults.dictionary(forKey: memoryKey)?[slot(appID, steam)]) as? [String], pair.count == 2 else { return nil }
        return Remembered(option: pair[0], label: pair[1])
    }

    static func remember(_ choice: Choice, label: String, appID: Int, steam: Steam, defaults: UserDefaults = .standard) {
        var all = defaults.dictionary(forKey: memoryKey) ?? [:]
        all[slot(appID, steam)] = [choice.id, label]
        defaults.set(all, forKey: memoryKey)
    }

    /// Steam's first chosen again: no choice on file.
    static func forget(appID: Int, steam: Steam, defaults: UserDefaults = .standard) {
        var all = defaults.dictionary(forKey: memoryKey) ?? [:]
        guard all.removeValue(forKey: slot(appID, steam)) != nil else { return }
        defaults.set(all, forKey: memoryKey)
    }
}

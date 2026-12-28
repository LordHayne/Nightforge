import Foundation
import os

/// Anti-cheat and other stores' launchers by the paths of a game's files: the sections [AntiCheat] and [Launcher] of SteamDB's
/// FileDetectionRuleSets (MIT, profiles/LICENSE-filedetectionrulesets), kept as profiles/file-detection.json
/// (scripts/build-file-detection.py) and in the app as Contents/Resources/file-detection.json. A rule is a regular expression
/// over a file's path inside the game folder, "/" between folders, case ignored; a folder's path ends in "/" here.
///
/// Data from elsewhere, read with care: only a small part of the syntax is accepted (`check`) – literal text, a backslash
/// before a punctuation mark, "^", "$", groups "(?:…)" with "|", and "?" after a character or a group. Without "*", "+" or
/// "{n}" no rule can backtrack for long, and `maxBranches` bounds the ways through one. Paths longer than `maxPathLength`
/// aren't asked, and a look ends after its time (`find`). A file broken anywhere, or of a newer format, isn't used at all:
/// the next source serves. The sources: the signed profile list's `fileDetection` (`inProfileList`, so new rules come without
/// an app version) and the app's own copy, the newer of the two by their upstream commit (`pick`); then GameAnalysis knows
/// anti-cheat and launchers by its own short lists alone, as before. What a found anti-cheat means
/// for a game is `AntiCheatSystem.table`'s, and the profile lists go first (AntiCheatWay.fileBlock).
struct FileDetection: @unchecked Sendable {  // NSRegularExpression is immutable and safe to share
    static let formatVersion = 1
    static let maxPatternLength = 200
    static let maxBranches = 64
    static let maxDepth = 4
    static let maxRules = 200
    static let maxPatternsPerName = 16
    static let maxPathLength = 400
    static let maxFileSize = 256 << 10

    enum Section: String { case antiCheat, launcher }

    struct Rule {
        let section: Section
        let name: String
        let regex: NSRegularExpression
        /// Text every match holds, lower-cased: a path without it isn't asked.
        let needle: String
        /// Its section and name, numbered: what a look finds once (`find`).
        fileprivate(set) var key = 0
    }

    let rules: [Rule]
    /// How many sections and names the rules have (`Rule.key`).
    private let keys: Int
    /// The upstream commit the rules are from (`source.commit`).
    let commit: String?
    /// When that commit was made (`source.commitDate`, as `git log --format=%cI` writes it); nil where the file doesn't say
    /// or it can't be read. How new the rules are, for `pick`.
    let commitDate: Date?
    /// Where they were read from.
    var origin = Origin.builtIn

    enum Origin: String {
        /// The signed profile list, online or kept (`fileDetection`).
        case list
        /// The app's own copy (Contents/Resources/file-detection.json).
        case builtIn
    }

    /// What a look found: names as the file has them, each once, in the file's order. `complete` is false when its time ran out
    /// before every path was asked.
    struct Found: Equatable {
        var antiCheat: [String] = []
        var launchers: [String] = []
        var complete = true
    }

    /// The app's own copy, read once; nil when it isn't there or can't be used.
    static let inApp: FileDetection? = Bundle.main.url(forResource: "file-detection", withExtension: "json").flatMap(load)

    /// The rules the profile list brought (`ProfileStore.use` puts them here); nil: none, the app's own count.
    private static let listed = OSAllocatedUnfairLock<FileDetection?>(initialState: nil)

    /// The rules in use: the newer of the list's and the app's own (`pick`), else nil (own names only).
    static var current: FileDetection? { pick(list: listed.withLock { $0 }, app: inApp) }

    /// The rules to use, chosen as WayRules.pick chooses the way rules: the newer of the signed list's and the app's own by
    /// when their upstream commit was made (`commitDate`). The list's when both are from the same commit or the same time, or
    /// when either doesn't say when (as before the comparison: the list first). One alone serves; neither: nil.
    static func pick(list: FileDetection?, app: FileDetection?) -> FileDetection? {
        guard let list, let app else { return list ?? app }
        guard list.commit != app.commit, let listed = list.commitDate, let own = app.commitDate, own > listed else { return list }
        return app
    }

    static func setListed(_ rules: FileDetection?) { listed.withLock { $0 = rules } }

    static func load(_ url: URL) -> FileDetection? {
        (try? Data(contentsOf: url)).flatMap { parse($0) }
    }

    /// The `fileDetection` of a profile list (scripts/build-profiles.py), checked like the app's own file: size, format,
    /// names, patterns. Nil when the list has none (one from before it) or one this Nightforge can't read whole – a newer
    /// format too – and then the next source serves.
    static func inProfileList(_ data: Data) -> FileDetection? {
        guard let list = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let object = list["fileDetection"],
              JSONSerialization.isValidJSONObject(object), let inner = try? JSONSerialization.data(withJSONObject: object)
        else { return nil }
        return parse(inner, origin: .list)
    }

    /// The line the log gets when rules are chosen (once per load of a list): where they come from and how many there are;
    /// `listed`: the list's, when it brought some – the app's own then are newer (`pick`).
    static func sourceNote(_ rules: FileDetection?, listed: FileDetection? = nil) -> String {
        switch rules?.origin {
        case .list?: return "File detection: rules from the profile list (\(rules?.rules.count ?? 0))"
        case .builtIn?: return "File detection: rules built in (\(rules?.rules.count ?? 0))" + (listed != nil ? ", newer than the profile list's" : "")
        case nil: return "File detection: no rule file, own names only"
        }
    }

    private struct Document: Decodable {
        let formatVersion: Int
        let source: Source?
        let antiCheat: [Named]
        let launcher: [Named]

        struct Source: Decodable {
            let commit: String?
            /// Read leniently: a date that isn't text leaves the rules undated (`pick`), it doesn't break the file.
            let commitDate: String?

            enum CodingKeys: String, CodingKey { case commit, commitDate }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                commit = try container.decodeIfPresent(String.self, forKey: .commit)
                commitDate = try? container.decodeIfPresent(String.self, forKey: .commitDate)
            }
        }
        struct Named: Decodable {
            let name: String
            let patterns: [String]
        }
    }

    /// The rules of a file as scripts/build-file-detection.py writes it; nil for one that is too big, of another format, or has a
    /// single name or pattern beyond the bounds – then none of it counts.
    static func parse(_ data: Data, origin: Origin = .builtIn) -> FileDetection? {
        guard data.count <= maxFileSize, let document = try? JSONDecoder().decode(Document.self, from: data),
              document.formatVersion == formatVersion
        else { return nil }
        var rules: [Rule] = []
        for (section, entries) in [(Section.antiCheat, document.antiCheat), (.launcher, document.launcher)] {
            var names = Set<String>()
            for entry in entries {
                guard names.insert(entry.name).inserted, isName(entry.name),
                      (1...maxPatternsPerName).contains(entry.patterns.count) else { return nil }
                for pattern in entry.patterns {
                    guard let (_, needle) = check(pattern),
                          let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
                    else { return nil }
                    rules.append(Rule(section: section, name: entry.name, regex: regex, needle: needle))
                }
            }
        }
        guard !rules.isEmpty, rules.count <= maxRules else { return nil }
        var numbers: [String: Int] = [:]
        for index in rules.indices {
            let key = rules[index].section.rawValue + "." + rules[index].name
            rules[index].key = numbers[key] ?? numbers.count
            numbers[key] = rules[index].key
        }
        let date = document.source?.commitDate.flatMap { ISO8601DateFormatter().date(from: $0) }
        return FileDetection(rules: rules, keys: numbers.count, commit: document.source?.commit, commitDate: date, origin: origin)
    }

    static func isName(_ name: String) -> Bool {
        (1...40).contains(name.utf8.count) && name.utf8.allSatisfy { byte in
            (0x30...0x39).contains(byte) || (0x41...0x5A).contains(byte) || (0x61...0x7A).contains(byte) || byte == 0x5F
        }
    }

    /// The rules' names that hold for `paths` (inside the game folder, lower-cased, a folder's with "/" at its end). Each path
    /// is asked only of the rules whose text it holds, each name is found once, and after `budget` seconds the look ends.
    func find(in paths: [String], budget: TimeInterval = 3) -> Found {
        let start = Date()
        let needles = rules.map { Array($0.needle.utf8) }
        var hit = [Bool](repeating: false, count: keys)
        var found = Found()
        for (index, original) in paths.enumerated() {
            if index % 256 == 255, Date().timeIntervalSince(start) > budget {
                found.complete = false
                break
            }
            var path = original
            guard path.utf8.count <= Self.maxPathLength else { continue }
            // The rules whose text the path holds (memmem over its bytes); only those are asked.
            let asked: [Int] = path.withUTF8 { bytes in
                guard let base = bytes.baseAddress else { return [] }
                return rules.indices.filter { rule in
                    !hit[rules[rule].key] && (needles[rule].isEmpty || needles[rule].withUnsafeBytes { needle in
                        memmem(base, bytes.count, needle.baseAddress, needle.count) != nil
                    })
                }
            }
            for rule in asked where !hit[rules[rule].key] {
                let range = NSRange(location: 0, length: (path as NSString).length)
                if rules[rule].regex.firstMatch(in: path, options: [], range: range) != nil { hit[rules[rule].key] = true }
            }
        }
        var named = Set<Int>()
        for rule in rules where hit[rule.key] && named.insert(rule.key).inserted {
            if rule.section == .antiCheat { found.antiCheat.append(rule.name) } else { found.launchers.append(rule.name) }
        }
        return found
    }

    /// The name a launcher goes by in Nightforge (GameAnalysis.launcher: "Starts through another launcher: …"), the same as
    /// Nightforge's own list has for the four it knew before; one not named here by its rule's name.
    static func launcherName(_ name: String) -> String {
        let names = [
            "Ubisoft": "Ubisoft Connect", "EA_App": "EA app", "Rockstar": "Rockstar Games Launcher",
            "Paradox_Launcher": "Paradox Launcher", "Wargaming": "Wargaming Game Center", "Gaijin": "Gaijin Launcher",
            "Glyph": "Glyph", "MyGames": "MY.GAMES Game Center", "Netmarble": "Netmarble Launcher", "Nexon": "Nexon Launcher",
        ]
        return names[name] ?? name.replacingOccurrences(of: "_", with: " ")
    }

    // MARK: - The accepted part of the syntax

    /// The ways through `pattern` and the longest text every match of it holds (lower-cased), for a pattern in the accepted
    /// part of the syntax; nil for any other. The same as check_pattern in scripts/build-file-detection.py.
    static func check(_ pattern: String) -> (branches: Int, needle: String)? {
        let bytes = Array(pattern.utf8)
        guard !bytes.isEmpty, bytes.count <= maxPatternLength, bytes.allSatisfy({ $0 < 0x80 }) else { return nil }
        var parser = PatternParser(text: bytes)
        guard let (branches, runs) = parser.alternation(), parser.at == bytes.count else { return nil }
        let needle = runs.max(by: { $0.count < $1.count }) ?? ""
        return (branches, needle.lowercased())
    }

    private struct PatternParser {
        let text: [UInt8]
        var at = 0
        var depth = 0

        static let literal = Set(Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-/!#%&',=@~\"<>:".utf8))
        static let escapable = Set(Array(".\\/-_()[]{}?*+|^$#&~!%,'=@:<>\"".utf8))

        var peek: UInt8? { at < text.count ? text[at] : nil }

        mutating func alternation() -> (Int, [String])? {
            guard let (first, runs) = sequence() else { return nil }
            var branches = first, count = 1
            while peek == UInt8(ascii: "|") {
                at += 1
                guard let (more, _) = sequence() else { return nil }
                branches += more
                count += 1
                if branches > FileDetection.maxBranches { return nil }
            }
            return (branches, count == 1 ? runs : [])
        }

        mutating func sequence() -> (Int, [String])? {
            var branches = 1
            var runs: [String] = []
            var run = ""
            while let char = peek, char != UInt8(ascii: "|"), char != UInt8(ascii: ")") {
                if char == UInt8(ascii: "(") {
                    guard at + 2 < text.count, text[at + 1] == UInt8(ascii: "?"), text[at + 2] == UInt8(ascii: ":"),
                          depth < FileDetection.maxDepth else { return nil }
                    at += 3
                    depth += 1
                    guard let (inner, innerRuns) = alternation(), peek == UInt8(ascii: ")") else { return nil }
                    at += 1
                    depth -= 1
                    let optional = takeOptional()
                    runs.append(run)
                    run = ""
                    if !optional { runs += innerRuns }
                    branches *= inner + (optional ? 1 : 0)
                } else if char == UInt8(ascii: "^") || char == UInt8(ascii: "$") {
                    at += 1
                    runs.append(run)
                    run = ""
                } else {
                    let literal: UInt8
                    if char == UInt8(ascii: "\\") {
                        guard at + 1 < text.count, Self.escapable.contains(text[at + 1]) else { return nil }
                        literal = text[at + 1]
                        at += 2
                    } else {
                        guard Self.literal.contains(char) else { return nil }
                        literal = char
                        at += 1
                    }
                    if takeOptional() {
                        runs.append(run)
                        run = ""
                        branches *= 2
                    } else {
                        run.append(Character(UnicodeScalar(literal)))
                    }
                }
                if branches > FileDetection.maxBranches { return nil }
            }
            runs.append(run)
            return (branches, runs.filter { !$0.isEmpty })
        }

        mutating func takeOptional() -> Bool {
            guard peek == UInt8(ascii: "?") else { return false }
            at += 1
            return true
        }
    }
}

/// What an anti-cheat found in a game's files means for it on a Mac, where no profile list knows the game
/// (AntiCheatWay.fileBlock; docs/ENTWURF-SMARTER-START.md, package 4b). The lists' word goes first, always.
enum AntiCheatEffect: String {
    /// Stops the game on a Mac, like the lists' blocked games: a kernel driver Wine can't load, and AreWeAntiCheatYet has nearly
    /// all of its games as broken or denied. Its way stays fixed.
    case stops
    /// Stops a game Steam lists no single player for; elsewhere it costs online play and single player usually starts – what
    /// the lists say for most Easy Anti-Cheat and BattlEye games (Proton runs them only through their Linux module, a Mac has
    /// none; AreWeAntiCheatYet has their games about half as broken, half as running). Its way stays fixed.
    case stopsOnlineOnlyGames
    /// Only online play: said on the game's page, the game starts, and its way may change (PunkBuster runs only when a server
    /// asks for it, and most of its servers are gone; old games keep their way rules and their ladder).
    case onlinePlay
    /// Runs under Wine: nothing is said (VAC; Counter-Strike 2 is blocked by its app ID in scripts/build-profiles.py).
    case harmless
    /// Not decided yet, or too little known: only named in a problem report until someone sets it here.
    case unknown

    /// Its way never changes by itself (NextStart.handsOff, WayRules.locked): it's in GameAnalysis.antiCheat.
    var locksWay: Bool { self == .stops || self == .stopsOnlineOnlyGames }
}

/// An anti-cheat by the name FileDetectionRuleSets gives it (`id`), the name players see (AreWeAntiCheatYet's, where it has
/// one), what it means on a Mac, and the file names Nightforge itself knows it by (lower-cased bare names anywhere in the
/// folder): those count beside the rule file, and alone where the file can't be read.
struct AntiCheatSystem: Equatable {
    let id: String
    let name: String
    let effect: AntiCheatEffect
    var ownFiles: [String] = []

    var locksWay: Bool { effect.locksWay }

    /// In the order they're named; the counts are the profile list's of 5.12.2026 (AreWeAntiCheatYet: blocked / online only).
    static let table: [AntiCheatSystem] = [
        AntiCheatSystem(id: "EasyAntiCheat", name: "Easy Anti-Cheat", effect: .stopsOnlineOnlyGames, ownFiles: ["easyanticheat"]),  // 148 / 183
        AntiCheatSystem(id: "BattlEye", name: "BattlEye", effect: .stopsOnlineOnlyGames, ownFiles: ["battleye"]),  // 37 / 32
        AntiCheatSystem(id: "EA_AntiCheat", name: "EA AntiCheat", effect: .stops, ownFiles: ["eaanticheat.gameservicelauncher.exe"]),  // 17 / 0
        AntiCheatSystem(id: "nProtect_GameGuard", name: "nProtect GameGuard", effect: .stops, ownFiles: ["gameguard.des"]),  // 29 / 2
        AntiCheatSystem(id: "XIGNCODE3", name: "XIGNCODE3", effect: .stops, ownFiles: ["x3.xem"]),  // 45 / 0
        AntiCheatSystem(id: "AntiCheatExpert", name: "Anti-Cheat Expert", effect: .stops),  // 18 / 1
        AntiCheatSystem(id: "BlackCipher", name: "Nexon Game Security", effect: .stops),  // 5 / 2
        AntiCheatSystem(id: "HackShield", name: "AhnLab HackShield", effect: .stops),  // 4 / 0
        AntiCheatSystem(id: "NetEase_AntiCheatExperts", name: "NetEase Anti-Cheat Expert", effect: .stops),  // 2 / 0
        AntiCheatSystem(id: "Ricochet", name: "Ricochet", effect: .stops),  // 5 / 0
        AntiCheatSystem(id: "TenProtect", name: "TenProtect", effect: .stops),  // 2 / 0
        AntiCheatSystem(id: "FredaikisAntiCheat", name: "Fredaikis Anti-Cheat", effect: .stops),  // 3 / 0
        AntiCheatSystem(id: "Vanguard", name: "Vanguard", effect: .stops),  // no rule: Riot's games aren't in Steam's depots
        AntiCheatSystem(id: "PunkBuster", name: "PunkBuster", effect: .onlinePlay),  // alone: 0 / 8
        AntiCheatSystem(id: "EQU8", name: "EQU8", effect: .unknown),  // 1 / 0, and Splitgate and Super Animal Royale run
        AntiCheatSystem(id: "AnyBrain", name: "AnyBrain", effect: .unknown),  // never alone, always beside Easy Anti-Cheat
        AntiCheatSystem(id: "NetEase_Yidun", name: "NetEase Yidun", effect: .unknown),  // 1 / 0: one game says too little
        AntiCheatSystem(id: "VAC", name: "VAC", effect: .harmless),  // no rule; Counter-Strike 2 by app ID (build-profiles.py)
    ]

    /// The system of a rule's name; one the table doesn't have yet counts as `.unknown`, by its rule's name.
    static func system(_ id: String) -> AntiCheatSystem {
        table.first { $0.id == id } ?? AntiCheatSystem(id: id, name: id.replacingOccurrences(of: "_", with: " "), effect: .unknown)
    }

    /// The effect of a name as players see it (GameAnalysis.antiCheat); `.unknown` for one the table doesn't have.
    static func effect(ofName name: String) -> AntiCheatEffect {
        table.first { $0.name == name }?.effect ?? .unknown
    }

    /// The systems in a game folder: the rule file's (`ruleNames`, FileDetection.Found.antiCheat) and Nightforge's own by
    /// `has` (a bare name anywhere in the folder), each once – the table's in its order, then others in the file's.
    static func found(ruleNames: [String], has: (String) -> Bool) -> [AntiCheatSystem] {
        let ids = Set(ruleNames).union(table.filter { $0.ownFiles.contains(where: has) }.map(\.id))
        return table.filter { ids.contains($0.id) } + ruleNames.filter { id in !table.contains { $0.id == id } }.map(system)
    }
}

import Foundation

/// Takes a game's saves along when it changes between its Windows and Mac versions. Steam Cloud
/// does that too, but only when the Steam that played last could upload them – one Steam sign-in
/// per account makes that miss now and then, and then the other version starts empty. So before
/// a version starts for the first time after a switch, every save folder it has (the folders
/// Steam Cloud uses, SteamCatalog.saveRules) that holds no saves yet gets the other version's.
/// Where both have saves and the other version's are newer, the player chooses which to continue
/// with (`newerElsewhere`, `takeNewer`); the ones replaced are backed up first. Nothing is ever
/// overwritten without asking.
enum SaveTransfer {
    /// Where the game's two versions keep their files: the Wine prefix and both install folders.
    struct Places {
        var prefix: URL
        /// The Windows user whose folders the games use (`gamesUser`).
        var windowsUser: String
        var windowsInstall: URL?
        var macHome: URL
        var macInstall: URL?
        /// This Mac's user: the name Wine before winecx gave the Windows user, and where Nightforge up to 0.3.7 looked.
        var macUser: String

        init(prefix: URL = Engine.prefix, windowsUser: String? = nil, windowsInstall: URL? = nil,
             macHome: URL = FileManager.default.homeDirectoryForCurrentUser, macInstall: URL? = nil, macUser: String = NSUserName()) {
            self.prefix = prefix
            self.windowsUser = windowsUser ?? Self.gamesUser(in: prefix, macUser: macUser)
            self.windowsInstall = windowsInstall
            self.macHome = macHome
            self.macInstall = macInstall
            self.macUser = macUser
        }

        /// As `init`: the games' own user folder in `prefix`.
        static func ofGames(prefix: URL = Engine.prefix, userName: String = NSUserName()) -> Places {
            Places(prefix: prefix, macUser: userName)
        }

        /// The folder in `drive_c/users` the games keep their files in. winecx names the Windows user "crossover",
        /// whoever plays:
        /// - A prefix an older engine began has the player's folder and "crossover" as a link to it
        ///   (Engine.linkCrossOverProfile): the folder behind the link, by its own name. A path over the link would list no
        ///   file (`files`), and a full save folder would pass for an empty one.
        /// - A prefix begun with winecx has "crossover" itself. The player's name led nowhere there (Hogwarts Legacy's
        ///   screen size, 24.12.2026), or to a folder Nightforge had made itself for what it wrote (`beside`): no game looks in that.
        /// - Without "crossover", or with a link that leads nowhere, the player's folder if it is there (winecx hasn't run in
        ///   it yet, and gets the link before it does).
        /// - No prefix yet: "crossover", the name winecx will give.
        static func gamesUser(in prefix: URL, macUser: String = NSUserName()) -> String {
            let fm = FileManager.default
            let users = prefix.appendingPathComponent("drive_c/users", isDirectory: true)
            let crossover = users.appendingPathComponent("crossover", isDirectory: true)
            guard fm.fileExists(atPath: crossover.path) else {
                return fm.fileExists(atPath: users.appendingPathComponent(macUser).path) ? macUser : "crossover"
            }
            // A link that leaves `users` stays a link here: windowsRoot takes nothing outside the prefix.
            let real = crossover.resolvingSymlinksInPath()
            return real.deletingLastPathComponent().path == users.resolvingSymlinksInPath().path ? real.lastPathComponent : "crossover"
        }

        /// The same with the player's own user folder, where that is a second one beside the games': Nightforge up to 0.3.7
        /// put saves there that no game of a prefix begun with winecx ever saw. nil where there is none, or it is the
        /// games' own (by name or over a link).
        var beside: Places? {
            let users = prefix.appendingPathComponent("drive_c/users", isDirectory: true)
            let own = users.appendingPathComponent(macUser, isDirectory: true)
            guard macUser != windowsUser, FileManager.default.fileExists(atPath: own.path),
                  own.resolvingSymlinksInPath().path != users.appendingPathComponent(windowsUser).resolvingSymlinksInPath().path
            else { return nil }
            var places = self
            places.windowsUser = macUser
            return places
        }
    }

    private static func key(_ appID: Int) -> String { "saves.lastVersion.\(appID)" }
    /// The Windows user whose folders were looked in at the last start of the game.
    private static func userKey(_ appID: Int) -> String { "saves.windowsUser.\(appID)" }

    /// The game's last start looked for the Windows version's saves in another user's folders than the games'. Up to
    /// 0.3.7 that was always the player's own (`Places.gamesUser`), and nothing was noted: a missing note means that name.
    private static func lookedElsewhere(appID: Int, places: Places, defaults: UserDefaults) -> Bool {
        (defaults.string(forKey: userKey(appID)) ?? places.macUser) != places.windowsUser
    }

    /// The save folders of `platform` a copy failed to fill (Pair.name). The game starts all the same and begins saves of its
    /// own there: newer than the ones left behind, so by their age alone nobody was ever asked, and a full game looked lost.
    private static func leftKey(_ appID: Int, _ platform: Platform) -> String { "saves.leftBehind.\(platform.rawValue).\(appID)" }
    static func leftBehind(appID: Int, platform: Platform, defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: leftKey(appID, platform)) ?? [])
    }

    /// Before `platform` starts: copies saves over if the game last ran as the other version (or
    /// Nightforge hasn't seen it run yet, or looked in the wrong place then). Returns how many files were copied.
    @discardableResult
    static func beforeStart(appID: Int, platform: Platform, rules: [SaveRule], places: Places,
                            defaults: UserDefaults = .standard) -> Int {
        guard isSwitch(appID: appID, platform: platform, places: places, defaults: defaults) else { return 0 }
        var (copied, whole, left) = fill(pairs(to: platform, rules: rules, places: places))
        // Once per game: the saves an earlier Nightforge put where no game looks, for a folder still empty on both sides.
        if lookedElsewhere(appID: appID, places: places, defaults: defaults), let beside = places.beside {
            let found = fill(platform == .mac ? pairs(to: .mac, rules: rules, places: beside) : pairs(from: beside, rules: rules, to: places))
            if found.copied > 0 { GameLog.note("Saves in the Windows folder no game looks in: \(found.copied) copied to the game's, the others stay there") }
            copied += found.copied
            whole = whole && found.whole
        }
        if left.isEmpty {
            defaults.removeObject(forKey: leftKey(appID, platform))
        } else {
            left += leftBehind(appID: appID, platform: platform, defaults: defaults)
            defaults.set(Set(left).sorted(), forKey: leftKey(appID, platform))
        }
        // Not all copied (a full disk): noted as seen, no later start would look again, and the game began from nothing for
        // good. Without a note the next start of either version counts as a switch.
        guard whole else {
            defaults.removeObject(forKey: key(appID))
            return copied
        }
        defaults.set(platform.rawValue, forKey: key(appID))
        defaults.set(places.windowsUser, forKey: userKey(appID))
        return copied
    }

    /// A start after a switch, or the first Nightforge sees – or the first since it looks in the games' own Windows
    /// folders: whatever a switch before that missed (a Mac save that never reached the Windows version, newer Windows
    /// saves nobody was asked about) is looked at once more, by the same rules.
    static func isSwitch(appID: Int, platform: Platform, places: Places = Places(), defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: key(appID)) != platform.rawValue || lookedElsewhere(appID: appID, places: places, defaults: defaults)
    }

    /// One save folder of the version played before (`source`) and the same of the one starting.
    struct Pair {
        let source: URL
        let target: URL
        let pattern: String
        let recursive: Bool
        /// Where it goes in a backup, e.g. "WinAppDataRoaming/Hades".
        let name: String

        var sourceSaves: [String] { SaveTransfer.files(in: source, matching: pattern, recursive: recursive) }
        var targetSaves: [String] { SaveTransfer.files(in: target, matching: pattern, recursive: recursive) }
    }

    /// Every save folder the other version has, paired with this version's.
    static func pairs(to platform: Platform, rules: [SaveRule], places: Places) -> [Pair] {
        var pairs: [Pair] = []
        for rule in rules {
            // Rules come from Steam's catalog and the online profiles: nothing may climb out of a save folder.
            guard ![rule.path, rule.macAddPath].contains(where: { $0.split(whereSeparator: { $0 == "/" || $0 == "\\" }).contains("..") }),
                  let windows = windowsRoot(rule.root, places), let macRootName = rule.macRoot,
                  let mac = macRoot(macRootName, places)
            else { continue }
            let (from, to) = platform == .mac
                ? (windows, mac.appendingPathComponent(rule.macAddPath))
                : (mac.appendingPathComponent(rule.macAddPath), windows)
            for folder in resolve(rule.path, under: from)
            where isSaveFolder(folder, root: rule.root, rule) && isSaveFolder(rule.macAddPath + "/" + folder, root: macRootName, rule) {
                pairs.append(Pair(source: from.appendingPathComponent(folder, isDirectory: true),
                                  target: to.appendingPathComponent(folder, isDirectory: true),
                                  pattern: rule.pattern, recursive: rule.recursive,
                                  name: rule.root + (folder.isEmpty ? "" : "/" + folder)))
            }
        }
        return pairs
    }

    /// The save folders the rules name under one Windows user (`from`), paired with the same under the games' (`to`).
    static func pairs(from: Places, rules: [SaveRule], to places: Places) -> [Pair] {
        rules.flatMap { rule -> [Pair] in
            // The install folder is the same for both.
            guard rule.root.lowercased() != "gameinstall", !rule.path.split(whereSeparator: { $0 == "/" || $0 == "\\" }).contains(".."),
                  let source = windowsRoot(rule.root, from), let target = windowsRoot(rule.root, places) else { return [] }
            return resolve(rule.path, under: source).filter { isSaveFolder($0, root: rule.root, rule) }.map { folder in
                Pair(source: source.appendingPathComponent(folder, isDirectory: true), target: target.appendingPathComponent(folder, isDirectory: true),
                     pattern: rule.pattern, recursive: rule.recursive, name: rule.root + (folder.isEmpty ? "" : "/" + folder))
            }
        }
    }

    /// A save folder a rule may name, on one side (`relative` to `root`): `takeNewer` empties it of
    /// what the other side lacks. Never a root itself – Application Support and Caches hold every app's
    /// files, a Windows root every program's – but the game's own folder, and that not as a whole
    /// (all files through all folders).
    static func isSaveFolder(_ relative: String, root: String, _ rule: SaveRule) -> Bool {
        let parts = relative.split(whereSeparator: { $0 == "/" || $0 == "\\" }).filter { $0 != "." }
        guard !parts.contains("..") else { return false }
        guard parts.isEmpty else { return true }
        return root.lowercased() == "gameinstall" && !(rule.recursive && ["*", "*.*"].contains(rule.pattern))
    }

    /// Fills each empty save folder of `platform` from the other version's: all of its saves or none. A copy that stopped
    /// halfway (a full disk) left a folder that counted as filled, and the rest never came (audit of 24.12.2026) – what was
    /// copied of it goes again, so the next start tries anew.
    static func carryOver(to platform: Platform, rules: [SaveRule], places: Places) -> Int {
        fill(pairs(to: platform, rules: rules, places: places)).copied
    }

    private static let stagingMark = ".nightforge-"

    /// The folder `fill` and `takeNewer` copy into, beside the save folder: ".Saves.nightforge-<UUID>". One left there by a copy
    /// cut off may lie in another rule's folder: it is no save and no account's folder (`files`, `resolve`).
    static func isStaging(_ name: String) -> Bool {
        guard name.hasPrefix("."), let mark = name.range(of: stagingMark, options: .backwards) else { return false }
        return UUID(uuidString: String(name[mark.upperBound...])) != nil
    }

    /// One save copied, its folder made. Without the Finder's "Locked": the copy kept it, and could be neither renamed nor removed.
    private static func copySave(_ save: URL, to copy: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: save, to: copy)
        if (try? fm.attributesOfItem(atPath: copy.path))?[.immutable] as? Bool == true { try fm.setAttributes([.immutable: false], ofItemAtPath: copy.path) }
    }

    /// `whole`: no folder was left empty because its copy failed; `left`: the ones that were.
    private static func fill(_ pairs: [Pair]) -> (copied: Int, whole: Bool, left: [String]) {
        let fm = FileManager.default
        var copied = 0, left: [String] = []
        // Which are empty is looked at before the first is filled: two rules may name one folder ("*.sav" and "*").
        for pair in pairs.filter({ !$0.sourceSaves.isEmpty && $0.targetSaves.isEmpty }) {
            let saves = pair.sourceSaves
            // Copied beside the folder first, on its volume, then renamed into place: Nightforge ended in the middle of a long
            // copy left a folder with some of the saves, which counted as filled for good.
            let target = pair.target.resolvingSymlinksInPath()
            let name = ".\(target.lastPathComponent)" + stagingMark, parent = target.deletingLastPathComponent()
            for stale in (try? fm.contentsOfDirectory(atPath: parent.path)) ?? [] where stale.hasPrefix(name) && isStaging(stale) {
                try? fm.removeItem(at: parent.appendingPathComponent(stale, isDirectory: true))  // of a copy cut off before
            }
            let staging = parent.appendingPathComponent(name + UUID().uuidString, isDirectory: true)
            // No room beside it (a link to a drive itself: /Volumes takes no folder): straight into place, as ever.
            let beside = (try? fm.createDirectory(at: staging, withIntermediateDirectories: true)) != nil
            defer { try? fm.removeItem(at: staging) }
            var placed: [URL] = []
            do {
                var ready: [(copy: URL, destination: URL)] = []
                for relative in saves {
                    let destination = target.appendingPathComponent(relative), copy = staging.appendingPathComponent(relative)
                    guard !fm.fileExists(atPath: destination.path) else { continue }  // no save by the rule's words, but there
                    if beside {
                        try copySave(pair.source.appendingPathComponent(relative), to: copy)
                        ready.append((copy, destination))
                    } else {
                        placed.append(destination)
                        try copySave(pair.source.appendingPathComponent(relative), to: destination)
                    }
                }
                for (copy, destination) in ready {
                    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try fm.moveItem(at: copy, to: destination)
                    placed.append(destination)
                }
                copied += placed.count
            } catch {
                left.append(pair.name)
                for file in placed { try? fm.removeItem(at: file) }
                GameLog.note("The saves of the other version didn't all copy (\(error.localizedDescription)): none taken, the next start tries again")
            }
        }
        return (copied, left.isEmpty, left)
    }

    // MARK: - Both versions have saves

    /// The newest save on each side where the version played before has newer ones, or ones that never came over.
    struct Newer: Equatable {
        let theirs: Date
        let ours: Date
        var theirsIsNewer: Bool { theirs > ours }
    }

    /// Folders both versions have filled, the other one with newer saves – the ones `carryOver`
    /// leaves alone. The same files on both sides don't count. `leftBehind`: folders to ask about whichever side is newer.
    static func newerPairs(to platform: Platform, rules: [SaveRule], places: Places, leftBehind: Set<String> = []) -> [(pair: Pair, newer: Newer)] {
        pairs(to: platform, rules: rules, places: places).compactMap { pair in
            let theirs = pair.sourceSaves, ours = pair.targetSaves
            guard !theirs.isEmpty, !ours.isEmpty, !same(theirs, in: pair.source, as: ours, in: pair.target),
                  let theirsNewest = newest(theirs, in: pair.source), let oursNewest = newest(ours, in: pair.target),
                  theirsNewest.timeIntervalSince(oursNewest) > 2 || leftBehind.contains(pair.name)
            else { return nil }
            return (pair, Newer(theirs: theirsNewest, ours: oursNewest))
        }
    }

    /// Across all folders: the newest save of each side, nil when the starting version is up to date.
    static func newerElsewhere(to platform: Platform, rules: [SaveRule], places: Places, leftBehind: Set<String> = []) -> Newer? {
        let found = newerPairs(to: platform, rules: rules, places: places, leftBehind: leftBehind).map(\.newer)
        guard let theirs = found.map(\.theirs).max(), let ours = found.map(\.ours).max() else { return nil }
        return Newer(theirs: theirs, ours: ours)
    }

    /// Continues with the other version's newer saves: this version's go to `backup` first, then
    /// each such folder gets exactly the other version's saves. Those are copied into a folder beside
    /// it first and only then renamed into place, each over its old one at once, so a copy that fails
    /// (a save that can't be read, a full disk) leaves this version's saves as they were. Throws
    /// before changing a folder whose backup or copy failed; `PartlyTaken` if it stopped while
    /// changing one. Returns how many files were copied.
    @discardableResult
    static func takeNewer(to platform: Platform, rules: [SaveRule], places: Places, leftBehind: Set<String> = [], backup: URL) throws -> Int {
        let fm = FileManager.default
        var copied = 0
        for (pair, _) in newerPairs(to: platform, rules: rules, places: places, leftBehind: leftBehind) {
            let ours = pair.targetSaves
            let target = pair.target.resolvingSymlinksInPath()  // the folder itself, where a link leads to it
            for relative in ours {
                let destination = backup.appendingPathComponent(pair.name, isDirectory: true).appendingPathComponent(relative)
                try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: target.appendingPathComponent(relative), to: destination)
            }
            let theirs = pair.sourceSaves
            // Beside the folder, on its volume: a rename there is one step.
            let staging = target.deletingLastPathComponent()
                .appendingPathComponent(".\(target.lastPathComponent)\(stagingMark)\(UUID().uuidString)", isDirectory: true)
            defer { try? fm.removeItem(at: staging) }
            for relative in theirs { try copySave(pair.source.appendingPathComponent(relative), to: staging.appendingPathComponent(relative)) }
            do {
                for relative in theirs {
                    let destination = target.appendingPathComponent(relative)
                    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    guard rename(staging.appendingPathComponent(relative).path, destination.path) == 0 else {
                        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                    }
                    copied += 1
                }
                // By case-insensitive name: on the usual Mac volume "Save1.dat" and "SAVE1.DAT" are one file, and
                // the rename above has just put the other version's save there (8.11.).
                let taken = Set(theirs.map { $0.lowercased() })
                for relative in Set(ours) where !taken.contains(relative.lowercased()) {
                    try fm.removeItem(at: target.appendingPathComponent(relative))
                }
            } catch {
                throw PartlyTaken(backup: backup, reason: error.localizedDescription)
            }
        }
        return copied
    }

    /// takeNewer stopped while it changed a save folder (a rename, a removal): the saves from before
    /// are in `backup`.
    struct PartlyTaken: LocalizedError {
        let backup: URL
        let reason: String
        var errorDescription: String? { L10n.t("%@; the saves from before are in %@", reason, backup.path) }
    }

    /// Where a switch's replaced saves are kept: Nightforge's Backups folder, by game and time.
    static func backupFolder(game: String, platform: Platform, now: Date = Date(), support: URL = Engine.supportDir) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        let safe = game.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        return support.appendingPathComponent("Backups/\(safe.isEmpty ? "Game" : safe)-saves-\(formatter.string(from: now))/" +
                                              (platform == .mac ? "Mac version" : "Windows version"), isDirectory: true)
    }

    private static func newest(_ files: [String], in folder: URL) -> Date? {
        files.compactMap { try? folder.appendingPathComponent($0).resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max()
    }

    private static func same(_ a: [String], in folderA: URL, as b: [String], in folderB: URL) -> Bool {
        // A port can spell a save's name differently: compared without case, as on the usual Mac volume.
        let others = Dictionary(b.map { ($0.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        guard a.count == b.count, Set(a.map { $0.lowercased() }) == Set(others.keys) else { return false }
        return a.allSatisfy { name in
            others[name.lowercased()].map {
                FileManager.default.contentsEqual(atPath: folderA.appendingPathComponent(name).path,
                                                  andPath: folderB.appendingPathComponent($0).path)
            } ?? false
        }
    }

    /// A Windows root inside the Wine prefix. Folders that still lead out of it (a user folder
    /// linked to the Mac's own) are left alone: macOS would ask for access to them. Profiles'
    /// settings files use the same roots (Engine.applyFileEdits, Engine.applyIniSettings).
    static func windowsRoot(_ root: String, _ places: Places) -> URL? {
        let user = places.prefix.appendingPathComponent("drive_c/users/\(places.windowsUser)", isDirectory: true)
        let folder: URL
        switch root.lowercased() {
        case "gameinstall": return places.windowsInstall
        case "winappdataroaming": folder = user.appendingPathComponent("AppData/Roaming", isDirectory: true)
        case "winappdatalocal": folder = user.appendingPathComponent("AppData/Local", isDirectory: true)
        case "winappdatalocallow": folder = user.appendingPathComponent("AppData/LocalLow", isDirectory: true)
        case "winmydocuments": folder = user.appendingPathComponent("Documents", isDirectory: true)
        case "winsavedgames": folder = user.appendingPathComponent("Saved Games", isDirectory: true)
        default: return nil
        }
        // Inside means in the prefix's folder: "Prefix-old" beside it starts with the same letters. Also where the folder's
        // end isn't there yet: a user folder that leads out would get it made there.
        return Engine.isInside(folder, places.prefix) ? folder : nil
    }

    /// A macOS root. Documents, Desktop and Downloads are out: reading them makes macOS ask.
    private static func macRoot(_ root: String, _ places: Places) -> URL? {
        switch root.lowercased() {
        case "gameinstall": return places.macInstall
        case "macappsupport": return places.macHome.appendingPathComponent("Library/Application Support", isDirectory: true)
        case "maccaches": return places.macHome.appendingPathComponent("Library/Caches", isDirectory: true)
        default: return nil
        }
    }

    /// The concrete folders a rule's path names under `root`. Placeholders like {64BitSteamID}
    /// match whatever folder is there ("st_76561199960265729"), so no account ID is needed.
    static func resolve(_ path: String, under root: URL) -> [String] {
        var found = [""]
        for part in path.split(separator: "/").map(String.init) where !part.isEmpty {
            guard part.contains("{") else {
                found = found.map { $0.isEmpty ? part : $0 + "/" + part }
                continue
            }
            let pattern = part.replacingOccurrences(of: #"\{[^}]*\}"#, with: "*", options: .regularExpression)
            found = found.flatMap { parent -> [String] in
                let entries = (try? FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent(parent).path)) ?? []
                return entries.filter { fnmatch(pattern, $0, 0) == 0 && !isStaging($0) }.map { parent.isEmpty ? $0 : parent + "/" + $0 }
            }
        }
        return found
    }

    /// Files under `folder` matching `pattern`, as paths relative to it. The folder may be reached over a link (saves
    /// moved to another drive): listed is what lies behind it. The paths of a listing over a link don't begin with the
    /// link's, so a full folder came out empty – and got the other version's saves among its own.
    static func files(in folder: URL, matching pattern: String, recursive: Bool) -> [String] {
        let fm = FileManager.default, folder = folder.resolvingSymlinksInPath()
        guard let entries = fm.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey],
                                          options: recursive ? [] : [.skipsSubdirectoryDescendants])
        else { return [] }
        let base = folder.standardizedFileURL.path + "/"
        var result: [String] = []
        for case let url as URL in entries {
            if isStaging(url.lastPathComponent) {
                entries.skipDescendants()
                continue
            }
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                  fnmatch(pattern, url.lastPathComponent, 0) == 0,
                  url.lastPathComponent != "steam_autocloud.vdf",
                  url.lastPathComponent != ".DS_Store"  // Finder's, in any folder someone opened: no save
            else { continue }
            let path = url.standardizedFileURL.path
            if path.hasPrefix(base) { result.append(String(path.dropFirst(base.count))) }
        }
        return result
    }
}

// Moving saves between a game's two versions where it's easy to get wrong: folders with spaces and umlauts, a
// step that fails halfway, a backup folder that's already there, every kind of Wine prefix there is, saves an earlier
// Nightforge put where no game looks. tests/MacVersionTest and tests/ProfileFilesTest hold the everyday cases.
// tests/SaveTransferEdgeTest/run.sh
import Foundation

@main
struct SaveTransferEdgeTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        TestDefaults.useWorkFolder()
        oddFolders()
        backupInTheWay()
        fileWhereAFolderIs()
        firstAndLaterStarts()
        allOrNone()
        copiedBeside()
        startAfterAFailedCopy()
        freshSaveAfterAFailedCopy()
        gamesUser()
        everyPrefix()
        wrongPlaceBefore()
        oneMoreLook()
        savesOverALink()
        print(failures == 0 ? "✓ Saves in odd places" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func oddFolders() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        world.write("slot", to: world.windows.appendingPathComponent("Unterordner ä/slot 1.sav"))
        world.write("cfg", to: world.windows.appendingPathComponent("settings.cfg"))
        let copied = SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places)
        check(copied == 2, "both files, the one in a folder with an umlaut too: \(copied)")
        check(world.read(world.mac.appendingPathComponent("Unterordner ä/slot 1.sav")) == "slot", "the save arrives at its place")
        check(SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places) == 0, "a folder that has saves isn't filled again")
    }

    /// A copy that stops halfway takes nothing over: a folder with some of the saves would count as filled for good.
    static func allOrNone() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        let names = ["a.sav", "b.sav", "c.sav"]
        for name in names { world.write(name, to: world.windows.appendingPathComponent(name)) }
        let closed = world.windows.appendingPathComponent("b.sav").path
        try? FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: closed)
        let halfway = SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places)
        check(halfway == 0 && names.allSatisfy { world.read(world.mac.appendingPathComponent($0)) == nil },
              "one save can't be read: none is taken (\(halfway))")
        // Final audit, B8: what a copy leaves when Nightforge is ended in the middle of it lies beside the folder, never in it.
        let parent = world.mac.deletingLastPathComponent(), stem = ".\(world.mac.lastPathComponent).nightforge-"
        func beside() -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: parent.path)) ?? []).filter { $0.hasPrefix(stem) }.sorted() }
        check(beside().isEmpty, "a copy that failed leaves nothing beside the folder: \(beside())")
        world.write("half", to: parent.appendingPathComponent(stem + UUID().uuidString + "/a.sav"))
        world.write("not ours", to: parent.appendingPathComponent(stem + "mine/a.sav"))
        try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: closed)
        let whole = SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places)
        check(whole == 3 && names.allSatisfy { world.read(world.mac.appendingPathComponent($0)) == $0 }, "the next start takes all three (\(whole))")
        check(beside() == [stem + "mine"], "and clears away what a copy cut off left, nothing else: \(beside())")
    }

    /// What a copy beside the folder must not make worse than one straight into it (the look at the final audit's own fixes, 25.12.2026).
    static func copiedBeside() {
        let fm = FileManager.default
        // A save locked in the Finder: its copy stays locked, and a locked file is neither renamed nor removed.
        let world = SaveWorld()
        defer { world.cleanUp() }
        let locked = world.windows.appendingPathComponent("a.sav"), parent = world.mac.deletingLastPathComponent()
        world.write("locked", to: locked)
        try? fm.setAttributes([.immutable: true], ofItemAtPath: locked.path)
        check(SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places) == 1 && world.read(world.mac.appendingPathComponent("a.sav")) == "locked", "a locked save comes over")
        check((try? fm.contentsOfDirectory(atPath: parent.path)) == [world.mac.lastPathComponent], "and leaves nothing beside the folder")
        world.write("newer", to: world.windows.appendingPathComponent("b.sav"), age: -60)
        try? fm.setAttributes([.immutable: true], ofItemAtPath: world.windows.appendingPathComponent("b.sav").path)
        check((try? SaveTransfer.takeNewer(to: .mac, rules: world.rules, places: world.places, backup: world.backup)) == 2
              && world.read(world.mac.appendingPathComponent("b.sav")) == "newer", "the newer ones too")
        for name in ["a.sav", "b.sav"] { try? fm.setAttributes([.immutable: false], ofItemAtPath: world.windows.appendingPathComponent(name).path) }

        // The folder is there, the one above it takes nothing new, like /Volumes for a save folder that is a link to a drive.
        let shut = SaveWorld()
        defer { shut.cleanUp() }
        shut.write("slot", to: shut.windows.appendingPathComponent("deep/a.sav"))
        try? fm.createDirectory(at: shut.mac, withIntermediateDirectories: true)
        let above = shut.mac.deletingLastPathComponent().path
        try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: above)
        let copied = SaveTransfer.carryOver(to: .mac, rules: shut.rules, places: shut.places)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: above)
        check(copied == 1 && shut.read(shut.mac.appendingPathComponent("deep/a.sav")) == "slot", "no room beside it: straight into it (\(copied))")

        // What a copy cut off left in another rule's folder is no save, and no account's folder.
        let left = ".7.nightforge-" + UUID().uuidString
        let other = SaveWorld()
        defer { other.cleanUp() }
        other.write("half", to: other.mac.appendingPathComponent(left + "/a.sav"))
        other.write("whole", to: other.windows.appendingPathComponent("a.sav"))
        check(SaveTransfer.isStaging(left) && !SaveTransfer.isStaging("Saves.nightforge-1") && !SaveTransfer.isStaging(".nightforge-moving-7"), "its name")
        check(SaveTransfer.files(in: other.mac, matching: "*", recursive: true).isEmpty, "not among the saves")
        check(SaveTransfer.resolve("{64BitSteamID}", under: other.mac).isEmpty, "nor an account")
        check(SaveTransfer.carryOver(to: .mac, rules: other.rules, places: other.places) == 1 && other.read(other.mac.appendingPathComponent("a.sav")) == "whole",
              "the folder counts as empty and is filled")

        // Two rules for one folder: what the first brings doesn't make it full for the second.
        let two = SaveWorld()
        defer { two.cleanUp() }
        for name in ["a.sav", "b.cfg"] { two.write(name, to: two.windows.appendingPathComponent(name)) }
        let rules = ["*.sav", "*"].map { SaveRule(root: "WinAppDataRoaming", path: "Spiel ü/Saves", pattern: $0, recursive: true, macRoot: "MacAppSupport", macAddPath: "") }
        check(SaveTransfer.carryOver(to: .mac, rules: rules, places: two.places) == 2 && two.read(two.mac.appendingPathComponent("b.cfg")) == "b.cfg", "both rules' files come")
    }

    /// The same through the start itself: one whose copy failed isn't noted as seen, or no later start would look again.
    static func startAfterAFailedCopy() {
        for besideOnly in [false, true] {
            let world = SaveWorld()
            defer { world.cleanUp() }
            let defaults = TestDefaults.suite("saves-failed-\(besideOnly)")
            Kind.crossoverAlone.make(in: world.places.prefix)
            let games = windowsSaves(world, user: "crossover")
            // The Mac's saves, or those an earlier Nightforge put where no game looks.
            let source = besideOnly ? windowsSaves(world, user: "Jörg") : world.mac
            let names = ["a.sav", "b.sav"]
            for name in names { world.write(name, to: source.appendingPathComponent(name)) }
            let closed = source.appendingPathComponent("b.sav").path
            defaults.set("mac", forKey: "saves.lastVersion.7")
            try? FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: closed)
            check(start(.windows, world, defaults) == 0 && world.read(games.appendingPathComponent("a.sav")) == nil, "nothing came over (\(besideOnly))")
            for platform in [Platform.windows, .mac] {
                check(SaveTransfer.isSwitch(appID: 7, platform: platform, places: found(in: world), defaults: defaults),
                      "a start of the \(platform.rawValue) version looks once more (\(besideOnly))")
            }
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: closed)
            check(start(.windows, world, defaults) == 2 && names.allSatisfy { world.read(games.appendingPathComponent($0)) == $0 },
                  "the next start takes them all (\(besideOnly))")
            check(!SaveTransfer.isSwitch(appID: 7, platform: .windows, places: found(in: world), defaults: defaults), "and then it's done (\(besideOnly))")
        }
    }

    /// The same, and the game wrote a save of its own before the next start: newer than the ones left behind, so by their age
    /// nobody was asked. Now the player is, for these folders only, and either answer ends it.
    static func freshSaveAfterAFailedCopy() {
        for takes in [true, false] {
            let world = SaveWorld()
            defer { world.cleanUp() }
            let defaults = TestDefaults.suite("saves-fresh-\(takes)")
            Kind.crossoverAlone.make(in: world.places.prefix)
            let games = windowsSaves(world, user: "crossover")
            world.write("forty hours", to: world.mac.appendingPathComponent("a.sav"), age: 5000)
            let closed = world.mac.appendingPathComponent("a.sav").path
            defaults.set("mac", forKey: "saves.lastVersion.7")
            try? FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: closed)
            _ = start(.windows, world, defaults)
            let left = SaveTransfer.leftBehind(appID: 7, platform: .windows, defaults: defaults)
            check(left.count == 1 && SaveTransfer.leftBehind(appID: 7, platform: .mac, defaults: defaults).isEmpty, "the folder is noted, for the version that lacks it (\(left))")
            world.write("five minutes", to: games.appendingPathComponent("a.sav"))
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: closed)
            let places = found(in: world)
            check(SaveTransfer.newerElsewhere(to: .windows, rules: world.rules, places: places) == nil, "by its age the fresh save wins without a word")
            let asked = SaveTransfer.newerElsewhere(to: .windows, rules: world.rules, places: places, leftBehind: left)
            check(asked?.theirsIsNewer == false, "but the player is asked, and told which one is newer")
            if takes {
                let taken = (try? SaveTransfer.takeNewer(to: .windows, rules: world.rules, places: places, leftBehind: left, backup: world.backup)) ?? -1
                check(taken == 1 && world.read(games.appendingPathComponent("a.sav")) == "forty hours", "the old saves come over")
                let kept = (FileManager.default.enumerator(at: world.backup, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []).compactMap { world.read($0) }
                check(kept.contains("five minutes"), "and the fresh one is in the backup (\(kept))")
            }
            _ = start(.windows, world, defaults)
            check(world.read(games.appendingPathComponent("a.sav")) == (takes ? "forty hours" : "five minutes"), "what the player chose stays (\(takes))")
            check(SaveTransfer.leftBehind(appID: 7, platform: .windows, defaults: defaults).isEmpty
                  && !SaveTransfer.isSwitch(appID: 7, platform: .windows, places: found(in: world), defaults: defaults), "and nobody asks again (\(takes))")
        }
    }

    static func backupInTheWay() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        world.write("mine", to: world.mac.appendingPathComponent("a.sav"), age: 500)
        world.write("newer", to: world.windows.appendingPathComponent("a.sav"))
        world.write("earlier run", to: world.backup.appendingPathComponent("WinAppDataRoaming/Spiel ü/Saves/a.sav"))
        var failed = false
        do { _ = try SaveTransfer.takeNewer(to: .mac, rules: world.rules, places: world.places, backup: world.backup) } catch { failed = true }
        check(failed, "a backup that can't be written stops it")
        check(world.read(world.mac.appendingPathComponent("a.sav")) == "mine", "and this version's save stays as it was")
        check(world.read(world.backup.appendingPathComponent("WinAppDataRoaming/Spiel ü/Saves/a.sav")) == "earlier run", "the earlier backup too")
    }

    /// The other side has a file where this one has a folder: it stops, and says where the old saves are.
    static func fileWhereAFolderIs() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        world.write("inner", to: world.mac.appendingPathComponent("data/inner.sav"), age: 500)
        world.write("other", to: world.windows.appendingPathComponent("data"))
        do {
            _ = try SaveTransfer.takeNewer(to: .mac, rules: world.rules, places: world.places, backup: world.backup)
            check(false, "a file over a folder can't just work")
        } catch let error as SaveTransfer.PartlyTaken {
            check(error.backup == world.backup, "it says where the saves from before are")
        } catch {
            check(false, "the wrong error: \(error)")
        }
        check(world.read(world.backup.appendingPathComponent("WinAppDataRoaming/Spiel ü/Saves/data/inner.sav")) == "inner", "this version's save is in the backup")
        let leftovers = (try? FileManager.default.contentsOfDirectory(atPath: world.mac.deletingLastPathComponent().path)) ?? []
        check(!leftovers.contains { $0.contains(".nightforge-") }, "nothing of the attempt lies around: \(leftovers)")
    }

    static func firstAndLaterStarts() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        let defaults = TestDefaults.suite("saves-start")
        world.write("win", to: world.windows.appendingPathComponent("a.sav"))
        check(SaveTransfer.isSwitch(appID: 7, platform: .mac, places: world.places, defaults: defaults), "Nightforge hasn't seen it: counts as a switch")
        check(SaveTransfer.beforeStart(appID: 7, platform: .mac, rules: world.rules, places: world.places, defaults: defaults) == 1, "the first start takes the save along")
        check(!SaveTransfer.isSwitch(appID: 7, platform: .mac, places: world.places, defaults: defaults), "then it's the version last played")
        world.write("win2", to: world.windows.appendingPathComponent("b.sav"))
        check(SaveTransfer.beforeStart(appID: 7, platform: .mac, rules: world.rules, places: world.places, defaults: defaults) == 0, "the next start of the same version copies nothing")
        check(SaveTransfer.isSwitch(appID: 7, platform: .windows, places: world.places, defaults: defaults), "the other version is a switch")
    }

    // MARK: Which Windows user folder is the games'

    /// The kinds of prefix a player can have. winecx calls the Windows user "crossover", Wine before it the player's name.
    enum Kind: CaseIterable {
        case oldLinked, oldNotYetLinked, twoFolders, crossoverAlone, linkFromAnotherMac, deadLink, none

        /// Where the games keep their files in it.
        var user: String {
            switch self {
            case .oldLinked, .oldNotYetLinked, .deadLink: return "Jörg"
            case .linkFromAnotherMac: return "Vorher"
            case .twoFolders, .crossoverAlone, .none: return "crossover"
            }
        }

        func make(in prefix: URL) {
            let fm = FileManager.default, users = prefix.appendingPathComponent("drive_c/users", isDirectory: true)
            func folder(_ name: String) { try? fm.createDirectory(at: users.appendingPathComponent(name), withIntermediateDirectories: true) }
            func link(to name: String) { try? fm.createSymbolicLink(atPath: users.appendingPathComponent("crossover").path, withDestinationPath: name) }
            switch self {
            case .oldLinked: folder("Jörg"); link(to: "Jörg")
            case .oldNotYetLinked: folder("Jörg")
            case .twoFolders: folder("Jörg"); folder("crossover")
            case .crossoverAlone: folder("crossover")
            case .linkFromAnotherMac: folder("Vorher"); link(to: "Vorher")
            case .deadLink: folder("Jörg"); link(to: "gone")
            case .none: break
            }
        }
    }

    /// The places as Nightforge finds them by itself: no user named.
    static func found(in world: SaveWorld) -> SaveTransfer.Places {
        SaveTransfer.Places(prefix: world.places.prefix, macHome: world.places.macHome, macUser: "Jörg")
    }

    static func windowsSaves(_ world: SaveWorld, user: String) -> URL {
        world.places.prefix.appendingPathComponent("drive_c/users/\(user)/AppData/Roaming/Spiel ü/Saves", isDirectory: true)
    }

    static func gamesUser() {
        for kind in Kind.allCases {
            let world = SaveWorld()
            defer { world.cleanUp() }
            kind.make(in: world.places.prefix)
            let places = found(in: world)
            check(places.windowsUser == kind.user, "\(kind): the games' folder is \(kind.user), not \(places.windowsUser)")
            check(SaveTransfer.Places.ofGames(prefix: world.places.prefix, userName: "Jörg").windowsUser == kind.user, "\(kind): the same for the screen size")
            check((places.beside?.windowsUser == "Jörg") == (kind == .twoFolders), "\(kind): a second folder only where there are two (\(places.beside?.windowsUser ?? "none"))")
        }
        // A link out of the prefix: nothing is read or written there.
        let world = SaveWorld()
        defer { world.cleanUp() }
        let users = world.places.prefix.appendingPathComponent("drive_c/users", isDirectory: true)
        let outside = world.root.appendingPathComponent("elsewhere", isDirectory: true)
        try? FileManager.default.createDirectory(at: users, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try? FileManager.default.createSymbolicLink(at: users.appendingPathComponent("crossover"), withDestinationURL: outside)
        check(SaveTransfer.windowsRoot("WinAppDataRoaming", found(in: world)) == nil, "a user folder outside the prefix is left alone")
        check(SaveTransfer.Places().windowsUser == SaveTransfer.Places.gamesUser(in: Engine.prefix), "without a word about the user it's the games'")
    }

    /// Both ways in every kind of prefix: the saves come from and go to the folder the games use, and one with saves stays.
    static func everyPrefix() {
        for kind in Kind.allCases {
            let world = SaveWorld()
            defer { world.cleanUp() }
            kind.make(in: world.places.prefix)
            let places = found(in: world), games = windowsSaves(world, user: kind.user)
            world.write("mac", to: world.mac.appendingPathComponent("a.sav"), age: 60)
            check(SaveTransfer.carryOver(to: .windows, rules: world.rules, places: places) == 1
                  && world.read(games.appendingPathComponent("a.sav")) == "mac", "\(kind): the Mac's save arrives where the game looks")
            check(kind.user == "Jörg" || !FileManager.default.fileExists(atPath: windowsSaves(world, user: "Jörg").path), "\(kind): and nowhere else")

            // Played on with the Windows version: a full folder is full, whatever way leads to it.
            world.write("windows", to: games.appendingPathComponent("a.sav"))
            world.write("second", to: games.appendingPathComponent("b.sav"))
            world.write("other", to: world.mac.appendingPathComponent("c.sav"), age: 60)
            check(SaveTransfer.carryOver(to: .windows, rules: world.rules, places: places) == 0
                  && world.read(games.appendingPathComponent("a.sav")) == "windows"
                  && !FileManager.default.fileExists(atPath: games.appendingPathComponent("c.sav").path), "\(kind): a folder with saves takes none in")
            check(SaveTransfer.newerElsewhere(to: .mac, rules: world.rules, places: places) != nil, "\(kind): the newer Windows saves are seen from the Mac version")
            check(SaveTransfer.newerElsewhere(to: .windows, rules: world.rules, places: places) == nil, "\(kind): nothing to ask the other way")
            let taken = (try? SaveTransfer.takeNewer(to: .mac, rules: world.rules, places: places, backup: world.backup)) ?? -1
            check(taken == 2 && world.read(world.mac.appendingPathComponent("a.sav")) == "windows"
                  && world.read(world.backup.appendingPathComponent("WinAppDataRoaming/Spiel ü/Saves/c.sav")) == "other",
                  "\(kind): taken over, the Mac's own in the backup (\(taken))")
        }
    }

    // MARK: Saves put in the wrong place by 0.3.7 and before

    /// A prefix begun with winecx, where Nightforge had put the Mac's saves under the player's name.
    static func wrongPlace(_ body: (SaveWorld, _ games: URL, _ wrong: URL, UserDefaults) -> Void) {
        let world = SaveWorld()
        defer { world.cleanUp() }
        Kind.crossoverAlone.make(in: world.places.prefix)
        let defaults = TestDefaults.suite("wrong-\(UUID().uuidString)")
        defaults.set("windows", forKey: "saves.lastVersion.7")  // as 0.3.7 noted it, without the user it looked under
        let wrong = windowsSaves(world, user: "Jörg")
        world.write("mac", to: wrong.appendingPathComponent("a.sav"), age: 600)
        body(world, windowsSaves(world, user: "crossover"), wrong, defaults)
        check(world.read(wrong.appendingPathComponent("a.sav")) == "mac", "what lies in the wrong place stays there")
    }

    static func start(_ platform: Platform, _ world: SaveWorld, _ defaults: UserDefaults) -> Int {
        SaveTransfer.beforeStart(appID: 7, platform: platform, rules: world.rules, places: found(in: world), defaults: defaults)
    }

    static func wrongPlaceBefore() {
        // Nothing where the game looks, and the Mac's saves gone since: the copy in the wrong place is the last one.
        wrongPlace { world, games, _, defaults in
            check(start(.windows, world, defaults) == 1 && world.read(games.appendingPathComponent("a.sav")) == "mac", "the Windows version gets it")
            try? FileManager.default.removeItem(at: games)
            check(start(.windows, world, defaults) == 0 && !FileManager.default.fileExists(atPath: games.path),
                  "once: saves the player deletes after that don't come back")
        }
        wrongPlace { world, games, _, defaults in
            check(start(.mac, world, defaults) == 1 && world.read(world.mac.appendingPathComponent("a.sav")) == "mac", "or the Mac version")
            check(!FileManager.default.fileExists(atPath: games.path), "and the Windows version's folder isn't touched for it")
        }
        // The Mac still has its saves, played on since: those go, not the old copy.
        wrongPlace { world, games, _, defaults in
            world.write("mac, later", to: world.mac.appendingPathComponent("a.sav"), age: 60)
            check(start(.windows, world, defaults) == 1 && world.read(games.appendingPathComponent("a.sav")) == "mac, later", "the Mac's newer save goes first")
        }
        // The game began anew where it looks: its saves stay, whatever their age.
        for age in [30.0, 6000] {
            wrongPlace { world, games, _, defaults in
                world.write("begun anew", to: games.appendingPathComponent("a.sav"), age: age)
                check(start(.windows, world, defaults) == 0 && world.read(games.appendingPathComponent("a.sav")) == "begun anew", "a save the game made stays (\(Int(age)) s)")
            }
        }
        // Files the other side doesn't have aren't mixed in.
        wrongPlace { world, games, wrong, defaults in
            world.write("old", to: wrong.appendingPathComponent("z.sav"), age: 600)
            world.write("begun anew", to: games.appendingPathComponent("a.sav"))
            _ = start(.windows, world, defaults)
            check(!FileManager.default.fileExists(atPath: games.appendingPathComponent("z.sav").path), "two states of a game are never mixed")
        }
    }

    /// The first start since Nightforge looks in the right folder counts as a switch once, and only where it looked wrong before.
    static func oneMoreLook() {
        wrongPlace { world, games, _, defaults in
            check(SaveTransfer.isSwitch(appID: 7, platform: .windows, places: found(in: world), defaults: defaults), "the same version again, but the last look was in the wrong place")
            _ = start(.windows, world, defaults)
            check(!SaveTransfer.isSwitch(appID: 7, platform: .windows, places: found(in: world), defaults: defaults), "after that it's a start like any other")
            check(SaveTransfer.isSwitch(appID: 7, platform: .mac, places: found(in: world), defaults: defaults), "a real switch stays one")
        }
        for kind in [Kind.oldLinked, .oldNotYetLinked] {
            let world = SaveWorld()
            defer { world.cleanUp() }
            kind.make(in: world.places.prefix)
            let defaults = TestDefaults.suite("right-\(UUID().uuidString)")
            defaults.set("windows", forKey: "saves.lastVersion.7")
            world.write("mac", to: world.mac.appendingPathComponent("a.sav"))
            check(!SaveTransfer.isSwitch(appID: 7, platform: .windows, places: found(in: world), defaults: defaults) && start(.windows, world, defaults) == 0,
                  "\(kind): it always looked right there, nothing new happens")
        }
    }

    // MARK: A save folder moved elsewhere, with a link in its place

    static func savesOverALink() {
        let world = SaveWorld()
        defer { world.cleanUp() }
        let moved = world.root.appendingPathComponent("Externe Platte/Spielstände", isDirectory: true)
        world.write("mine", to: moved.appendingPathComponent("a.sav"), age: 60)
        try? FileManager.default.createDirectory(at: world.mac.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.createSymbolicLink(at: world.mac, withDestinationURL: moved)
        world.write("theirs", to: world.windows.appendingPathComponent("b.sav"))
        check(SaveTransfer.carryOver(to: .mac, rules: world.rules, places: world.places) == 0
              && !FileManager.default.fileExists(atPath: moved.appendingPathComponent("b.sav").path), "a full folder behind a link isn't taken for an empty one")
        check(SaveTransfer.newerElsewhere(to: .mac, rules: world.rules, places: world.places) != nil, "newer saves are asked about there too")
        let taken = (try? SaveTransfer.takeNewer(to: .mac, rules: world.rules, places: world.places, backup: world.backup)) ?? -1
        check(taken == 1 && world.read(moved.appendingPathComponent("b.sav")) == "theirs" && world.read(moved.appendingPathComponent("a.sav")) == nil
              && world.read(world.backup.appendingPathComponent("WinAppDataRoaming/Spiel ü/Saves/a.sav")) == "mine", "and taken over behind the link, the old ones backed up")
        check((try? FileManager.default.destinationOfSymbolicLink(atPath: world.mac.path)) != nil, "the link stays")
        let around = ((try? FileManager.default.contentsOfDirectory(atPath: moved.deletingLastPathComponent().path)) ?? [])
        check(around == ["Spielstände"], "nothing of the exchange lies around: \(around)")
    }
}

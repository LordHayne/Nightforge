// The copy of a game's saves made before Epic's or GOG's cloud sync fetches (CloudSaveBackup): the first one, saves
// that didn't change, the one too many that sends the oldest away, folders that aren't its own, a full disk, links, an
// empty folder, a save that can't be read. All in folders beside the test program. tests/CloudSaveBackupTest/run.sh
import Foundation

@main
struct CloudSaveBackupTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let fm = FileManager.default
    static let work = Bundle.main.executableURL!.deletingLastPathComponent()
    static var worlds = 0

    /// A game's save folder, Nightforge's Backups folder and a home folder, all of them made up.
    struct World {
        let root: URL
        var saves: URL { root.appendingPathComponent("prefix/users/player/Saved Games/My Game", isDirectory: true) }
        var backups: URL { root.appendingPathComponent("support/Backups", isDirectory: true) }
        var home: URL { root.appendingPathComponent("home", isDirectory: true) }
        var elsewhere: URL { root.appendingPathComponent("elsewhere", isDirectory: true) }
        let began = Date(timeIntervalSince1970: 1_798_000_000)

        init() {
            worlds += 1
            root = work.appendingPathComponent("world-\(worlds)", isDirectory: true)
            for folder in [saves, home, elsewhere] { try! fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        }

        func write(_ text: String, to file: URL, minute: Int = 0) {
            try! fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try! Data(text.utf8).write(to: file)
            try! fm.setAttributes([.modificationDate: began.addingTimeInterval(Double(minute) * 60)], ofItemAtPath: file.path)
        }

        func read(_ file: URL) -> String? { (try? Data(contentsOf: file)).map { String(decoding: $0, as: UTF8.self) } }

        /// A backup `minute` minutes after the saves began.
        func backUp(minute: Int, store: String = "Epic", sources: [CloudSaveBackup.Source]? = nil, largest: Int64 = 1 << 30,
                    most: Int = 10_000, free: Int64 = 100 << 30) -> CloudSaveBackup.Outcome {
            CloudSaveBackup.run(sources ?? [CloudSaveBackup.Source(name: "My Game", folder: saves)], game: "My Game", store: store,
                                backups: backups, now: began.addingTimeInterval(Double(minute) * 60 + 1), largest: largest, most: most,
                                reserve: 1 << 30, home: home, free: { _ in free })
        }

        func name(minute: Int, store: String = "Epic") -> String {
            "My Game-\(store)-cloud-saves-" + CloudSaveBackup.stamp(began.addingTimeInterval(Double(minute) * 60 + 1))
        }

        /// Where the backup of that minute is.
        func place(minute: Int, store: String = "Epic") -> URL {
            backups.appendingPathComponent(name(minute: minute, store: store), isDirectory: true)
        }

        /// Everything in Backups, hidden folders too.
        var inBackups: [String] { ((try? fm.contentsOfDirectory(atPath: backups.path)) ?? []).sorted() }

        /// Every file below `folder`, links followed: what a careless copy would have taken along.
        func everything(below folder: URL) -> [String] {
            (fm.subpaths(atPath: folder.path) ?? []).sorted()
        }
    }

    static func main() async {
        names()
        firstAndUnchanged()
        oneTooManySendsTheOldestAway()
        theSameAgain()
        theCloudsByContent()
        await twoAtOnce()
        clocks()
        othersStay()
        fullDisk()
        links()
        nothingThere()
        tooMuch()
        cannotBeRead()
        severalFolders()
        cutOffBefore()
        epicsFolder()
        epicsFolderAfterAMove()
        savesBesideTheGame()
        await epicsFirstSync()
        print(failures == 0 ? "✓ Saves are copied before a cloud sync fetches" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    static func names() {
        check(CloudSaveBackup.safe("Baldur's Gate 3: Deluxe – Édition", fallback: "Game") == "Baldur s Gate 3 Deluxe Édition", "a name of letters and digits: \(CloudSaveBackup.safe("Baldur's Gate 3: Deluxe – Édition", fallback: "Game"))")
        check(CloudSaveBackup.safe("???", fallback: "Game") == "Game", "a name without a letter has one all the same")
        check(CloudSaveBackup.safe(String(repeating: "a", count: 300), fallback: "Game").count == 80, "a long name is cut")
        check(CloudSaveBackup.prefix(game: "My-Game", store: "GOG") == "My Game-GOG-cloud-saves-", "the hyphens are Nightforge's: \(CloudSaveBackup.prefix(game: "My-Game", store: "GOG"))")
        check(CloudSaveBackup.isStamp("2026-12-24-190301"), "a time")
        for wrong in ["2026-12-24-1903", "2026-12-24-19030a", "2026_12_24-190301", "old", "", "2026-12-24-1903011", "２０２６-12-24-190301"] {
            check(!CloudSaveBackup.isStamp(wrong), "no time: \(wrong)")
        }
        let prefix = CloudSaveBackup.prefix(game: "My Game", store: "Epic")
        let mine = ["My Game-Epic-cloud-saves-2026-12-24-190301", "My Game-Epic-cloud-saves-2026-12-23-080000"]
        let others = ["My Game-saves-2026-12-24-1903", "My Game-GOG-cloud-saves-2026-12-24-190301", "My Game 2-Epic-cloud-saves-2026-12-24-190301",
                      "My Game-Epic-cloud-saves-old", "My Game-Epic-cloud-saves-2026-12-24-190301 copy", ".My Game-Epic-cloud-saves-2026-12-24-190301",
                      "A My Game-Epic-cloud-saves-2026-12-24-190301"]
        check(CloudSaveBackup.own(mine + others, prefix: prefix) == mine.sorted(), "its own, oldest first: \(CloudSaveBackup.own(mine + others, prefix: prefix))")
        func outdated(_ names: String, large: String = "", size: Int64 = CloudSaveBackup.largest / 4, parts: [String: [String]] = [:]) -> String {
            CloudSaveBackup.outdated(names.map { (String($0), parts[String($0)] ?? ["saves"]) }) { large.contains($0) ? CloudSaveBackup.largest : size }.joined()
        }
        check(outdated("dacbe") == "a", "four that fill the room: beyond them the oldest goes: \(outdated("dacbe"))")
        check(outdated("abc", large: "abc").isEmpty && outdated("").isEmpty, "three stay, whatever they take")
        check(outdated("abcd", large: "abcd") == "a" && outdated("abcd", large: "b") == "a", "and nothing beside them that is too much")
        check(outdated("abcdef", large: "b", size: 1) == "b", "a large one goes before the small ones that are older: \(outdated("abcdef", large: "b", size: 1))")
        check(outdated("abcdefghijklmnopqrstuvwxyz", size: 1) == "abcdef", "never more than twenty: \(outdated("abcdefghijklmnopqrstuvwxyz", size: 1))")
        check(outdated("abcdefghijklmnopqrstuvwxyz", size: 1, parts: ["a": ["docs"], "b": ["docs"]]) == "acdefg", "each folder's newest is one of them: \(outdated("abcdefghijklmnopqrstuvwxyz", size: 1, parts: ["a": ["docs"], "b": ["docs"]]))")
        check(CloudSaveBackup.line(.unchanged, game: "My Game", store: "Epic") == nil && CloudSaveBackup.line(.nothing, game: "My Game", store: "Epic") == nil,
              "nothing copied, nothing to say")
        check(CloudSaveBackup.line(.saved(URL(fileURLWithPath: "/x/Backups/My Game-Epic-cloud-saves-2026-12-24-190301")), game: "My Game", store: "Epic")?
            .contains("Backups/My Game-Epic-cloud-saves-2026-12-24-190301") == true, "the log names the backup")
        for outcome in [CloudSaveBackup.Outcome.tooLarge, .noRoom, .failed("why")] {
            check(CloudSaveBackup.line(outcome, game: "My Game", store: "GOG")?.contains("no copy of the saves before GOG's cloud sync") == true, "the log says a copy wasn't made: \(outcome)")
        }
    }

    static func firstAndUnchanged() {
        let world = World()
        world.write("slot one", to: world.saves.appendingPathComponent("slot1.sav"))
        world.write("settings", to: world.saves.appendingPathComponent("Profile ä/settings.ini"))
        world.write("finder", to: world.saves.appendingPathComponent(".DS_Store"))
        let first = world.backUp(minute: 1)
        let folder = world.backups.appendingPathComponent(world.name(minute: 1), isDirectory: true)
        check(first == .saved(folder), "the first backup: \(first)")
        check(world.read(folder.appendingPathComponent("My Game/slot1.sav")) == "slot one", "the save is in it")
        check(world.read(folder.appendingPathComponent("My Game/Profile ä/settings.ini")) == "settings", "the one in a folder too")
        check(!fm.fileExists(atPath: folder.appendingPathComponent("My Game/.DS_Store").path), "the Finder's file is no save")
        check(world.read(world.saves.appendingPathComponent("slot1.sav")) == "slot one", "the save folder is as it was")
        check(world.inBackups == [world.name(minute: 1)], "one folder, nothing half done beside it: \(world.inBackups)")

        check(world.backUp(minute: 2) == .unchanged, "the same saves aren't copied again")
        check(world.backUp(minute: 2, store: "GOG") != .unchanged, "another store's backup isn't this one's")
        try? fm.removeItem(at: world.backups.appendingPathComponent(world.name(minute: 2, store: "GOG")))
        check(world.inBackups == [world.name(minute: 1)], "still one: \(world.inBackups)")

        // Same name, same size, another time: a save written again.
        world.write("slot two", to: world.saves.appendingPathComponent("slot1.sav"), minute: 3)
        check(world.backUp(minute: 4) == .saved(world.place(minute: 4)), "a save written again is copied")
        check(world.read(folder.appendingPathComponent("My Game/slot1.sav")) == "slot one", "the earlier backup keeps the earlier save")
        check(world.backUp(minute: 5) == .unchanged, "and once is enough")

        // A save that went: the folder isn't the one of the last backup.
        try! fm.removeItem(at: world.saves.appendingPathComponent("Profile ä/settings.ini"))
        check(world.backUp(minute: 6) == .saved(world.place(minute: 6)), "one save fewer is a change")

        // The same second twice: nothing is written over, and both are there, the later one last.
        world.write("slot 3!!", to: world.saves.appendingPathComponent("slot1.sav"), minute: 7)
        let again = world.backUp(minute: 6), next = String(world.name(minute: 6).dropLast()) + "2"
        check(world.name(minute: 6).hasSuffix("1") && again == .saved(world.backups.appendingPathComponent(next, isDirectory: true)), "a second backup in one second takes the next one: \(again)")
        check(world.read(world.place(minute: 6).appendingPathComponent("My Game/slot1.sav")) == "slot two"
              && world.read(world.backups.appendingPathComponent(next + "/My Game/slot1.sav")) == "slot 3!!" && world.inBackups.last == next, "each holds its own: \(world.inBackups)")
    }

    static func oneTooManySendsTheOldestAway() {
        let world = World()
        for round in 1...25 {
            world.write("round \(round)", to: world.saves.appendingPathComponent("slot.sav"), minute: round * 10)
            let outcome = world.backUp(minute: round * 10 + 1)
            check(outcome == .saved(world.place(minute: round * 10 + 1)), "backup \(round): \(outcome)")
            let expected = (max(1, round - 19)...round).map { world.name(minute: $0 * 10 + 1) }
            check(world.inBackups == expected, "after \(round) backups the last twenty are there: \(world.inBackups)")
        }
        check(world.read(world.place(minute: 61).appendingPathComponent("My Game/slot.sav")) == "round 6", "the oldest one kept is the sixth")

        // Large ones: as many as a gigabyte holds.
        let large = World(), file = large.saves.appendingPathComponent("slot.sav")
        for round in 1...7 {
            large.write("round \(round)", to: file)
            truncate(file.path, 200 << 20)  // it takes nothing on the disk
            try! fm.setAttributes([.modificationDate: large.began.addingTimeInterval(Double(round) * 600)], ofItemAtPath: file.path)
            _ = large.backUp(minute: round * 10)
        }
        check(large.inBackups == [3, 4, 5, 6, 7].map { large.name(minute: $0 * 10) }, "five of 200 MB, not a sixth: \(large.inBackups)")
    }

    /// Saves that an older backup holds already: no second copy, and that one goes last from now on.
    static func theSameAgain() {
        let world = World(), save = world.saves.appendingPathComponent("slot.sav")
        for round in 1...3 {
            world.write("round \(round)", to: save, minute: round)
            _ = world.backUp(minute: round * 10)
        }
        world.write("round 1", to: save, minute: 1)
        let folder = world.root.appendingPathComponent("made now", isDirectory: true)
        usleep(20_000)
        try! fm.createDirectory(at: folder, withIntermediateDirectories: true)
        usleep(20_000)
        let again = world.backUp(minute: 40), after = world.inBackups
        check(again == .unchanged && after == [20, 30, 40].map { world.name(minute: $0) } && world.read(world.place(minute: 40).appendingPathComponent("My Game/slot.sav")) == "round 1",
              "an older backup holds the same: it is the newest now: \(again), \(after)")
        // As a new copy would be: made since the folder is there (0.4.0's last round, CloudSaveSync).
        let copies = CloudSaveBackup.copies(of: "My Game", game: "My Game", store: "Epic", since: [folder], backups: world.backups)
        check(copies.map { world.read($0.appendingPathComponent("slot.sav")) } == ["round 1"], "and counts as made now: \(copies.map(\.path))")
        check(world.backUp(minute: 50) == .unchanged && world.inBackups == after, "the newest one stays as it is: \(world.inBackups)")
        world.write("round 2", to: save, minute: 9)
        check(world.backUp(minute: 60) == .saved(world.place(minute: 60)), "written again since: another save")
    }

    /// What comes from the cloud has the time of its fetch, or whatever the computer it came from said.
    static func theCloudsByContent() {
        let world = World()
        func backUp(_ text: String, written: Int, minute: Int) -> CloudSaveBackup.Outcome {
            world.write(text, to: world.elsewhere.appendingPathComponent("slot.sav"), minute: written)
            return world.backUp(minute: minute, sources: [.cloud(world.elsewhere)])
        }
        check(backUp("40 h", written: 0, minute: 1) == .saved(world.place(minute: 1)), "the cloud's save is copied")
        check(backUp("40 h", written: 5, minute: 6) == .unchanged, "fetched again, with another time: the same save")
        check(backUp("41 h", written: 5, minute: 7) == .saved(world.place(minute: 7)), "another one of the same size and time isn't")
        check(world.read(world.place(minute: 7).appendingPathComponent("Cloud/slot.sav")) == "41 h" && world.inBackups.count == 2, "both are there: \(world.inBackups)")
    }

    /// The oldest go by their names: a backup made while the clock was ahead, or before the hour that comes twice, isn't the newest for good.
    static func clocks() {
        let world = World(), prefix = CloudSaveBackup.prefix(game: "My Game", store: "Epic")
        for round in 1...22 {
            world.write("round \(round)", to: world.saves.appendingPathComponent("slot.sav"), minute: round)
            _ = world.backUp(minute: round == 1 ? 9_000 : round)
        }
        check(world.inBackups.count == 20 && world.read(world.backups.appendingPathComponent(world.inBackups.last! + "/My Game/slot.sav")) == "round 22", "a clock that was ahead: the last one is the newest: \(world.inBackups)")
        let now = world.began
        check(CloudSaveBackup.next(prefix, after: nil, now: now) == prefix + CloudSaveBackup.stamp(now)
              && CloudSaveBackup.next(prefix, after: prefix + "2020-01-01-000000", now: now) == prefix + CloudSaveBackup.stamp(now), "else its own second")
        check(CloudSaveBackup.next(prefix, after: prefix + "2099-10-25-025959", now: now) == prefix + "2099-10-25-030000"
              && CloudSaveBackup.next(prefix, after: prefix + "2099-12-31-235959", now: now) == prefix + "2100-01-01-000000", "the second after it, over the hour and the year")
    }

    static func othersStay() {
        let world = World()
        let outside = world.elsewhere.appendingPathComponent("kept", isDirectory: true)
        world.write("mine", to: outside.appendingPathComponent("precious.txt"))
        let strangers = [
            "My Game-saves-2026-12-01-1200/Windows version/WinSavedGames/slot.sav",      // a switch between the game's versions
            "My Game-GOG-cloud-saves-2020-01-01-000000/saves/slot.sav",                 // the same game from another store
            "My Game 2-Epic-cloud-saves-2020-01-01-000000/My Game 2/slot.sav",          // another game
            "My Game-Epic-cloud-saves-old/slot.sav",                                    // no time
            "My Game-Epic-cloud-saves-2020-01-01-000000 copy/slot.sav",                 // somebody's copy
            ".My Game 2-Epic-cloud-saves-2020-01-01-000000/My Game 2/slot.sav",         // another game's, cut off
            "Holiday pictures/a.jpg",
        ]
        for stranger in strangers { world.write("theirs", to: world.backups.appendingPathComponent(stranger)) }
        world.write("a file", to: world.backups.appendingPathComponent("My Game-Epic-cloud-saves-2020-01-02-000000"))
        try! fm.createSymbolicLink(at: world.backups.appendingPathComponent("My Game-Epic-cloud-saves-2020-01-03-000000"), withDestinationURL: outside)

        for round in 1...5 {
            world.write("round \(round)", to: world.saves.appendingPathComponent("slot.sav"), minute: round * 10)
            _ = world.backUp(minute: round * 10 + 1)
        }
        for stranger in strangers {
            check(world.read(world.backups.appendingPathComponent(stranger)) == "theirs", "not Nightforge's to take away: \(stranger)")
        }
        check(world.read(world.backups.appendingPathComponent("My Game-Epic-cloud-saves-2020-01-02-000000")) == "a file", "a file of that name stays")
        check((try? fm.destinationOfSymbolicLink(atPath: world.backups.appendingPathComponent("My Game-Epic-cloud-saves-2020-01-03-000000").path)) != nil,
              "a link of that name stays")
        check(world.read(outside.appendingPathComponent("precious.txt")) == "mine", "and so does what it leads to")
        let own = CloudSaveBackup.own(CloudSaveBackup.folders(in: world.backups), prefix: CloudSaveBackup.prefix(game: "My Game", store: "Epic"))
        check(own == [11, 21, 31, 41, 51].map { world.name(minute: $0) }, "its own: \(own)")
    }

    static func fullDisk() {
        let world = World()
        world.write(String(repeating: "x", count: 1000), to: world.saves.appendingPathComponent("slot.sav"))
        check(world.backUp(minute: 1, free: 200 << 20) == .noRoom, "a disk that is nearly full gets no copy")
        check(world.backUp(minute: 1, free: (1 << 30) + 999) == .noRoom, "one byte short of what stays free")
        check(world.inBackups.isEmpty, "and nothing is begun: \(world.inBackups)")
        check(world.read(world.saves.appendingPathComponent("slot.sav"))?.count == 1000, "the save is as it was")
        check(world.backUp(minute: 1, free: (1 << 30) + 1000) == .saved(world.place(minute: 1)), "with room it is made")
    }

    static func links() {
        let world = World()
        let outside = world.elsewhere.appendingPathComponent("Documents", isDirectory: true)
        world.write("a letter", to: outside.appendingPathComponent("letter.txt"))
        world.write("big", to: world.elsewhere.appendingPathComponent("big.bin"))
        world.write("slot", to: world.saves.appendingPathComponent("slot.sav"))
        try! fm.createSymbolicLink(at: world.saves.appendingPathComponent("My Documents"), withDestinationURL: outside)
        try! fm.createSymbolicLink(at: world.saves.appendingPathComponent("linked.sav"), withDestinationURL: world.elsewhere.appendingPathComponent("big.bin"))
        try! fm.createSymbolicLink(at: world.saves.appendingPathComponent("nowhere.sav"), withDestinationURL: world.elsewhere.appendingPathComponent("gone"))

        let files = CloudSaveBackup.files(in: world.saves) ?? []
        check(files.map(\.path) == ["slot.sav"], "links aren't followed and don't count: \(files.map(\.path))")
        let outcome = world.backUp(minute: 1)
        let folder = world.backups.appendingPathComponent(world.name(minute: 1), isDirectory: true)
        check(outcome == .saved(folder), "the saves beside a link are copied: \(outcome)")
        check(world.everything(below: folder) == ["My Game", "My Game/slot.sav"], "nothing from behind a link is in the backup: \(world.everything(below: folder))")
        check(world.read(outside.appendingPathComponent("letter.txt")) == "a letter" && world.read(world.elsewhere.appendingPathComponent("big.bin")) == "big",
              "what the links lead to is as it was")
        check(world.backUp(minute: 2) == .unchanged, "and the links don't make the saves look changed")

        // The save folder itself reached over a link, as a Windows user's folder can be: it is where the sync works.
        let linked = world.root.appendingPathComponent("prefix/users/player/Linked Saves")
        try! fm.createSymbolicLink(at: linked, withDestinationURL: world.saves)
        let over = world.backUp(minute: 3, store: "GOG", sources: [CloudSaveBackup.Source(name: "saves", folder: linked)])
        check(over == .saved(world.place(minute: 3, store: "GOG")), "a save folder behind a link is copied: \(over)")
        check(world.read(world.backups.appendingPathComponent(world.name(minute: 3, store: "GOG") + "/saves/slot.sav")) == "slot", "with its save")
    }

    static func nothingThere() {
        let world = World()
        check(world.backUp(minute: 1) == .nothing, "an empty save folder")
        world.write("finder", to: world.saves.appendingPathComponent(".DS_Store"))
        try! fm.createDirectory(at: world.saves.appendingPathComponent("Empty/Deeper"), withIntermediateDirectories: true)
        check(world.backUp(minute: 1) == .nothing, "folders without a save in them")
        check(world.backUp(minute: 1, sources: [CloudSaveBackup.Source(name: "gone", folder: world.root.appendingPathComponent("no such folder"))]) == .nothing,
              "a save folder that isn't there")
        check(world.backUp(minute: 1, sources: []) == .nothing, "no save folder at all")
        check(!fm.fileExists(atPath: world.backups.path), "not even the Backups folder is made")
    }

    static func tooMuch() {
        let world = World()
        for name in ["a.sav", "b.sav", "c.sav"] { world.write("0123456789", to: world.saves.appendingPathComponent(name)) }
        check(world.backUp(minute: 1, largest: 29) == .tooLarge, "more bytes than saves take")
        check(world.backUp(minute: 1, most: 2) == .tooLarge, "more files than saves take")
        check(CloudSaveBackup.files(in: world.saves, largest: 29) == nil && CloudSaveBackup.files(in: world.saves, largest: 30)?.count == 3, "the limit itself is fine")
        check(world.inBackups.isEmpty, "nothing is begun: \(world.inBackups)")
        check(world.backUp(minute: 1, largest: 30, most: 3) == .saved(world.place(minute: 1)), "within both it is made")

        // Two folders that are too much only together.
        let second = world.root.appendingPathComponent("prefix/second", isDirectory: true)
        world.write("0123456789", to: second.appendingPathComponent("d.sav"))
        let both = [CloudSaveBackup.Source(name: "one", folder: world.saves), CloudSaveBackup.Source(name: "two", folder: second)]
        let big = world.root.appendingPathComponent("prefix/big", isDirectory: true)
        world.write(String(repeating: "x", count: 40), to: big.appendingPathComponent("video.bk2"))
        let bigFirst = [CloudSaveBackup.Source(name: "big", folder: big)] + both
        // Final audit, B6: one that's too much took the backup of the others with it, and the sync fetched over them.
        let some = World()
        some.write("0123456789", to: some.saves.appendingPathComponent("a.sav"))
        let partly = some.backUp(minute: 2, sources: [CloudSaveBackup.Source(name: "big", folder: big), CloudSaveBackup.Source(name: "one", folder: some.saves)], largest: 39)
        check(partly == .saved(some.place(minute: 2)) && some.read(some.place(minute: 2).appendingPathComponent("one/a.sav")) == "0123456789"
              && !fm.fileExists(atPath: some.place(minute: 2).appendingPathComponent("big").path), "a folder that's too much is left out, the other is copied: \(partly)")
        check(some.backUp(minute: 3, sources: bigFirst.dropLast(2) + [CloudSaveBackup.Source(name: "one", folder: some.saves)], largest: 39) == .unchanged, "the same saves again: no second copy")
        check(CloudSaveBackup.files(in: world.saves, largest: 30)?.count == 3 && some.backUp(minute: 4, sources: both, largest: 39) == .saved(some.place(minute: 4))
              && CloudSaveBackup.folders(in: some.place(minute: 4)) == ["one"], "all folders count together: the second no longer fits")
        check(some.backUp(minute: 5, sources: [CloudSaveBackup.Source(name: "big", folder: big)], largest: 39) == .tooLarge, "nothing but too much: no backup, and it says so")

        // Backups without a folder don't push out the last one that has it: grown too large, or emptied by a sync.
        for emptied in [false, true] {
            let kept = World()
            let other = kept.root.appendingPathComponent("prefix/other", isDirectory: true)
            kept.write("the only copy", to: kept.saves.appendingPathComponent("a.sav"))
            let sources = [CloudSaveBackup.Source(name: "one", folder: kept.saves), CloudSaveBackup.Source(name: "other", folder: other)]
            for minute in 1...25 {
                kept.write(String(repeating: "r", count: minute), to: other.appendingPathComponent("b.sav"))  // a size of its own each time
                if minute == 3 {
                    if emptied { try! fm.removeItem(at: kept.saves.appendingPathComponent("a.sav")) } else {
                        kept.write(String(repeating: "x", count: 60), to: kept.saves.appendingPathComponent("a.sav"))
                    }
                }
                check(kept.backUp(minute: minute, sources: sources, largest: 50) == .saved(kept.place(minute: minute)), "round \(minute) is copied")
            }
            check(kept.inBackups == ([2] + Array(7...25)).map { kept.name(minute: $0) }, "the last ones, and the last with the first folder: \(kept.inBackups)")
            check(kept.read(kept.place(minute: 2).appendingPathComponent("one/a.sav")) == "the only copy", "its saves are still there (\(emptied ? "emptied" : "too large"))")
        }
        check(CloudSaveBackup.needed([("a", ["x", "y"]), ("b", ["X"]), ("c", ["x"])]) == ["c", "a"], "each folder's newest, by its name in any case")

        // Folders no game's saves fill alone.
        world.write("a letter", to: world.home.appendingPathComponent("Documents/letter.txt"))
        check(CloudSaveBackup.isTooWide(URL(fileURLWithPath: "/"), home: world.home), "the whole disk")
        check(CloudSaveBackup.isTooWide(world.home, home: world.home) && CloudSaveBackup.isTooWide(world.root, home: world.home), "the home folder and the one above it")
        check(!CloudSaveBackup.isTooWide(world.home.appendingPathComponent("Documents/My Games/Game"), home: world.home), "a folder in it is fine")
        check(!CloudSaveBackup.isTooWide(world.root.appendingPathComponent("homestead"), home: world.home), "a folder that only begins like it is another one")
        check(world.backUp(minute: 3, sources: [CloudSaveBackup.Source(name: "home", folder: world.home)]) == .tooLarge, "the home folder isn't copied")
        check(world.backUp(minute: 3, sources: [CloudSaveBackup.Source(name: "support", folder: world.backups.deletingLastPathComponent())]) == .tooLarge,
              "nor a folder the backups lie in")
        check(world.inBackups == [world.name(minute: 1)], "only the one backup: \(world.inBackups)")
    }

    static func cannotBeRead() {
        let world = World()
        world.write("round 1", to: world.saves.appendingPathComponent("slot.sav"))
        _ = world.backUp(minute: 1)
        world.write("round 2", to: world.saves.appendingPathComponent("slot.sav"), minute: 2)
        world.write("closed", to: world.saves.appendingPathComponent("zz closed.sav"), minute: 2)
        let closed = world.saves.appendingPathComponent("zz closed.sav").path
        chmod(closed, 0)
        defer { chmod(closed, 0o644) }
        let outcome = world.backUp(minute: 3)
        if case .failed = outcome {} else { check(false, "a save that can't be read: the copy fails and says so: \(outcome)") }
        check(world.inBackups == [world.name(minute: 1)], "half a backup doesn't stay, the earlier one does: \(world.inBackups)")
        check(world.read(world.saves.appendingPathComponent("slot.sav")) == "round 2", "the save folder is as it was")
        chmod(closed, 0o644)
        check(world.backUp(minute: 4) == .saved(world.place(minute: 4)), "next time it works")
        chmod(world.saves.path, 0o300)
        let unlisted = world.backUp(minute: 5)
        chmod(world.saves.path, 0o700)
        check(unlisted == .tooLarge && !unlisted.isKept, "a folder that can't be listed isn't an empty one: \(unlisted)")
    }

    static func severalFolders() {
        let world = World()
        let second = world.root.appendingPathComponent("prefix/users/player/Documents/My Game", isDirectory: true)
        let third = world.root.appendingPathComponent("prefix/users/player/AppData/My Game", isDirectory: true)
        let empty = world.root.appendingPathComponent("prefix/users/player/AppData/Empty", isDirectory: true)
        world.write("one", to: world.saves.appendingPathComponent("slot.sav"))
        world.write("two", to: second.appendingPathComponent("slot.sav"))
        world.write("three", to: third.appendingPathComponent("slot.sav"))
        try! fm.createDirectory(at: empty, withIntermediateDirectories: true)
        let sources = [CloudSaveBackup.Source(name: "saves", folder: world.saves), CloudSaveBackup.Source(name: "Saves", folder: second),
                       CloudSaveBackup.Source(name: "__default/..", folder: third), CloudSaveBackup.Source(name: "empty", folder: empty)]
        let outcome = world.backUp(minute: 1, store: "GOG", sources: sources)
        let folder = world.backups.appendingPathComponent(world.name(minute: 1, store: "GOG"), isDirectory: true)
        check(outcome == .saved(folder), "GOG's several save folders in one backup: \(outcome)")
        check(world.read(folder.appendingPathComponent("saves/slot.sav")) == "one" && world.read(folder.appendingPathComponent("Saves 2/slot.sav")) == "two",
              "two folders of one name each have their own: \(world.everything(below: folder))")
        check(world.read(folder.appendingPathComponent("default/slot.sav")) == "three", "a name can't lead out of the backup: \(world.everything(below: folder))")
        check(!fm.fileExists(atPath: folder.appendingPathComponent("empty").path), "an empty one leaves no folder")
        check(world.backUp(minute: 2, store: "GOG", sources: sources) == .unchanged, "unchanged, all of them")
        world.write("TWO", to: second.appendingPathComponent("slot.sav"), minute: 3)
        check(world.backUp(minute: 4, store: "GOG", sources: sources) == .saved(world.place(minute: 4, store: "GOG")),
              "a change in one of them is a change")
    }

    /// Saves in the game's own folder: Epic's lists say which files they are, however big the game is.
    static func savesBesideTheGame() {
        let world = World()
        for (file, text) in [("Game.exe", "MZ"), ("Data/big.pak", String(repeating: "x", count: 5000)), ("Saves/slot.sav", "ONE"), ("Saves/slot.log", "log")] {
            world.write(text, to: world.saves.appendingPathComponent(file))
        }
        let whole = [CloudSaveBackup.Source(name: "Game", folder: world.saves)]
        check(world.backUp(minute: 1, sources: whole, largest: 1000) == .tooLarge, "the whole folder is too much")
        let saves = [CloudSaveBackup.Source(name: "Game", folder: world.saves, filter: SaveFilter(include: ["Saves/*"], exclude: ["*.log"]))]
        check(world.backUp(minute: 2, sources: saves, largest: 1000) == .saved(world.place(minute: 2)), "the saves alone aren't")
        let copied = CloudSaveBackup.files(in: world.place(minute: 2))?.map(\.path)
        check(copied == ["Game/Saves/slot.sav"], "and nothing else is copied: \(copied ?? [])")
        world.write("newer", to: world.saves.appendingPathComponent("Data/big.pak"), minute: 3)
        check(world.backUp(minute: 4, sources: saves, largest: 1000) == .unchanged, "an update of the game is no change of the saves")
    }

    static func cutOffBefore() {
        let world = World()
        world.write("half", to: world.backups.appendingPathComponent(".My Game-Epic-cloud-saves-2020-01-01-000000/My Game/slot.sav"))
        world.write("slot", to: world.saves.appendingPathComponent("slot.sav"))
        check(world.backUp(minute: 1) == .saved(world.place(minute: 1)), "a backup after one that was cut off")
        check(world.inBackups == [world.name(minute: 1)], "what was cut off is gone: \(world.inBackups)")
    }

    static func epicsFolder() {
        let json = Data("""
        {"Fox": {"app_name": "Fox", "install_path": "/Games/Fox", "save_path": "/prefix/drive_c/users/crossover/AppData/Local/Fox/Saved/SaveGames"},
         "NoSync": {"app_name": "NoSync", "install_path": "/Games/NoSync", "save_path": null},
         "Never": {"app_name": "Never", "install_path": "/Games/Never"},
         "Open": {"app_name": "Open", "install_path": "/Games/Open", "save_path": "/prefix/{appdata}/Open"},
         "Percent": {"app_name": "Percent", "install_path": "/Games/Percent", "save_path": "/prefix/%LOCALAPPDATA%/Percent"},
         "Relative": {"app_name": "Relative", "install_path": "/Games/Relative", "save_path": "Saved/SaveGames"},
         "Root": {"app_name": "Root", "install_path": "/Games/Root", "save_path": "/"},
         "Number": {"app_name": "Number", "install_path": "/Games/Number", "save_path": 7}}
        """.utf8)
        check(EpicInstall.saveFolder(of: "Fox", fromJSON: json)?.path == "/prefix/drive_c/users/crossover/AppData/Local/Fox/Saved/SaveGames", "the folder legendary noted")
        for app in ["NoSync", "Never", "Open", "Percent", "Relative", "Root", "Number", "Unknown", ""] {
            check(EpicInstall.saveFolder(of: app, fromJSON: json) == nil, "no folder to go by: \(app)")
        }
        check(EpicInstall.saveFolder(of: "Fox", fromJSON: Data()) == nil && EpicInstall.saveFolder(of: "Fox", fromJSON: Data("[]".utf8)) == nil, "no list, no folder")
    }

    /// A game with its saves in its own folder, moved to a drive or back: `legendary move` leaves `save_path` at the old folder.
    static func epicsFolderAfterAMove() {
        let mac = URL(fileURLWithPath: "/prefix/drive_c/Program Files/Epic Games", isDirectory: true)
        let drive = "/Volumes/T7/Nightforge Games/Epic Games", other = "/Volumes/Samsung 2/Nightforge Games/Epic Games"
        func moved(from noted: String, to install: String) -> String? {
            let json = try? JSONSerialization.data(withJSONObject: ["Fox": ["app_name": "Fox", "install_path": install, "save_path": noted]])
            return EpicInstall.movedSaveFolder(of: "Fox", fromJSON: json ?? Data(), mac: mac)?.path
        }
        check(moved(from: mac.path + "/Fox/Game/Saves", to: drive + "/Fox") == drive + "/Fox/Game/Saves", "from the Mac to a drive")
        check(moved(from: drive + "/Fox/Game/Saves", to: mac.path + "/Fox") == mac.path + "/Fox/Game/Saves", "and back")
        check(moved(from: drive + "/Fox/Saves", to: other + "/Fox") == other + "/Fox/Saves", "from one drive to another")
        check(moved(from: mac.path + "/Fox", to: drive + "/Fox") == drive + "/Fox", "the game's folder itself")
        check(moved(from: mac.path + "/Fox/Fox/Saves", to: drive + "/Fox") == drive + "/Fox/Fox/Saves", "a folder of the game's name in it")
        for (noted, install) in [(drive + "/Fox/Saves", drive + "/Fox"), (mac.path + "/Fox/Saves", mac.path + "/Fox"),
                                 ("/prefix/drive_c/users/crossover/AppData/Local/Fox/Saved", drive + "/Fox"),
                                 ("/prefix/drive_c/users/crossover/Saved Games/Epic Games/Fox", drive + "/Fox"),
                                 (mac.path + "/Foxes/Saves", drive + "/Fox"), ("/Volumes/T7/Epic Games/Fox/Saves", mac.path + "/Fox")] {
            check(moved(from: noted, to: install) == nil, "stays as noted: \(noted), the game in \(install)")
        }
        check(EpicInstall.movedSaveFolder(of: "Fox", fromJSON: Data(), mac: mac) == nil, "no list, nothing to correct")
        check(EpicStore.movedArguments("Fox", URL(fileURLWithPath: drive + "/Fox/Saves", isDirectory: true))
              == ["sync-saves", "Fox", "-y", "--accept-path", "--skip-upload", "--skip-download", "--save-path", drive + "/Fox/Saves"], "after a move legendary is told the new folder, and no save moves with it")
    }

    /// Two at once for one game, before an update and for the sync it waits for no more: each is whole, or knows of the other's.
    @MainActor
    static func twoAtOnce() async {
        var kept = 0, whole = 0
        for round in 0..<40 {
            let world = World()
            for number in 0..<[20, 200][round % 2] { world.write("save \(number)", to: world.saves.appendingPathComponent("\(number).sav")) }
            async let one = Task.detached { world.backUp(minute: 0) }.value
            async let other = Task.detached { () -> CloudSaveBackup.Outcome in
                usleep(UInt32(round % 5) * 700)
                return world.backUp(minute: 0)
            }.value
            kept += await [one, other].filter(\.isKept).count
            let saves = world.everything(below: world.saves)
            if world.inBackups.contains(where: { world.everything(below: world.backups.appendingPathComponent($0 + "/My Game")) == saves }) { whole += 1 }
        }
        check(kept == 80 && whole == 40, "two copies at once: \(kept) of 80 are kept, \(whole) of 40 whole")

        // The main thread waits for neither.
        let world = World()
        world.write("41 h", to: world.saves.appendingPathComponent("a.sav"))
        let sources = [CloudSaveBackup.Source(name: "My Game", folder: world.saves)], backups = world.backups
        @Sendable func slow(_: URL) -> Int64 {
            usleep(400_000)
            return .max
        }
        async let update = CloudSaveBackup.beforeUpdate(sources, game: "My Game", store: "GOG", backups: backups, free: slow)
        async let fetch = CloudSaveBackup.beforeFetch(sources, game: "Another", store: "GOG", backups: backups, free: slow)
        let begun = Date()
        var last = begun, longest = 0.0
        while Date().timeIntervalSince(begun) < 0.7 {
            try? await Task.sleep(for: .milliseconds(5))
            longest = max(longest, Date().timeIntervalSince(last))
            last = Date()
        }
        let both = await [update, fetch], took = Date().timeIntervalSince(begun)
        check(both == [true, true] && took >= 0.8 && longest < 0.3, "one copy waits for the other, the main thread for none: \(both) after \(took) s, at most \(longest) s without it")
    }

    /// The first sync of a game: legendary is asked for the folder alone, with both directions off, and only then.
    static func epicsFirstSync() async {
        var list = #"{"Fox": {"app_name": "Fox", "save_path": null}}"#
        var asked: [[String]] = []
        func noted() -> URL? { EpicInstall.saveFolder(of: "Fox", fromJSON: Data(list.utf8)) }
        let first = await EpicStore.saveFolderBeforeFetch("Fox", noted: noted) { arguments in
            asked.append(arguments)
            list = #"{"Fox": {"app_name": "Fox", "save_path": "/prefix/Fox/SaveGames"}}"#
        }
        check(first?.path == "/prefix/Fox/SaveGames", "the folder is known before the first fetch")
        check(asked == [["sync-saves", "Fox", "-y", "--accept-path", "--skip-upload", "--skip-download"]], "asked once, and neither up nor down: \(asked)")
        let later = await EpicStore.saveFolderBeforeFetch("Fox", noted: noted) { asked.append($0) }
        check(later == first && asked.count == 1, "after that legendary isn't asked again")
        list = "{}"
        let unknown = await EpicStore.saveFolderBeforeFetch("Fox", noted: noted) { asked.append($0) }
        check(unknown == nil && asked.count == 2, "no folder to be had (offline, a path legendary can't work out): nil, and the sync goes on")
        // What legendary does with those switches is read from its source, for this version (docs/AUDIT-0.4-DATEIEN.md).
        let components = (try? String(contentsOfFile: "components/manifest.json", encoding: .utf8)) ?? ""
        check(components.contains("/legendary/releases/download/0.21.1/"), "another legendary: look at sync_saves in its cli.py first, then change this line")
        let store = (try? String(contentsOfFile: "Sources/Nightforge/EpicCloudSaves.swift", encoding: .utf8)) ?? ""
        let fetch = store.range(of: "private func take(").map { store[$0.upperBound...] } ?? ""
        let steps = ["await backUp(nil)", "turn.place", "SaveUndo.begin(", "ExactCopy.put(staged"].map { fetch.range(of: $0)?.lowerBound }
        check(!steps.contains(nil) && steps.compactMap { $0 } == steps.compactMap { $0 }.sorted(), "the copy, not once the game has started, the saves set aside, then what was fetched")
    }
}

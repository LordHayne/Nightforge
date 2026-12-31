// "Update" on a game's button (PlayerUpdates): what a press does, when Steam may be started again for an update and when it's
// given up, what is written into Steam's manifests and put back, the updater with a stand-in for legendary, gogdl and
// Steam, and the press on the real LibraryModel – which must start nothing: tests/PlayerUpdatesTest/run.sh
import AppKit
import Foundation

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        failures += 1
        print("✗ \(message)")
    }
}

/// Waits until `done` holds, three seconds at most.
@MainActor func until(_ done: () -> Bool) async {
    let start = Date()
    while !done(), Date().timeIntervalSince(start) < 3 { await ModelWorld.settle(5) }
}

let start = Date(timeIntervalSince1970: 1_800_000_000)
func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

// MARK: - The press

@MainActor func presses() {
    typealias Rules = PlayerUpdateRules
    func press(_ update: PlayerUpdate? = nil, canLoad: Bool = true, gaveUp: Bool = false, wantsPlay: Bool = false, at: TimeInterval = 10) -> Rules.Press {
        Rules.press(update, canLoad: canLoad, gaveUp: gaveUp, wantsPlay: wantsPlay, now: after(at))
    }
    check(press() == .begin(startsAfter: false), "\"Update\" loads and nothing starts")
    check(press(wantsPlay: true) == .begin(startsAfter: true), "\"Play\" from elsewhere loads and starts afterwards")
    check(press(canLoad: false) == .play && press(canLoad: false, wantsPlay: true) == .play, "nothing to load alone: the start as ever")
    check(press(gaveUp: true) == .play, "one that couldn't load leaves it to the start: the button never leads nowhere")

    var update = PlayerUpdate(id: .steam(1), name: "A", phase: .loading(3), startsAfter: false, pressed: start)
    check(press(update) == .startAfter(true), "again: it starts afterwards")
    check(press(update, at: 0.3) == .nothing, "a double click isn't \"start it afterwards\"")
    check(press(update, wantsPlay: true, at: 0.3) == .startAfter(true), "Play from elsewhere counts at once")
    check(press(update, canLoad: false) == .startAfter(true), "with the update gone from the library already, the press still is the update's")
    update.startsAfter = true
    check(press(update) == .startAfter(false), "and again: taken back")
    check(press(update, wantsPlay: true) == .nothing, "Play from elsewhere never takes it back")

    func alone(_ provider: Provider, _ platform: Platform = .windows, builtIn: Bool = true, signedIn: Bool = false) -> Bool {
        Rules.loadsAlone(provider: provider, platform: platform, builtIn: builtIn, signedIn: signedIn)
    }
    check(alone(.steam) && alone(.epic, signedIn: true) && alone(.gog, signedIn: true) && alone(.gog, .mac, signedIn: true), "Steam in our bottle, Epic, GOG")
    check(!alone(.steam, .mac) && !alone(.steam, builtIn: false) && !alone(.battlenet, .mac, signedIn: true), "not Steam for Mac's, another bottle's, Battle.net's")
    check(!alone(.epic) && !alone(.gog), "signed out: the start sees to it")
}

@MainActor func ends() {
    typealias Rules = PlayerUpdateRules
    let failures: [PlayerUpdateEnd] = [.offline, .noRoomForSaves, .savesBusy, .stopped("x"), .steam(.noRoom), .steam(.signIn), .steam(.notBegun), .steam(.stalled)]
    for end in failures { check(!Rules.startsNow(end, startsAfter: true, gameUnderWay: false), "\(end): no start, though it was wanted") }
    for end in [PlayerUpdateEnd.updated, .addOnFailed("a", "b")] {
        check(Rules.startsNow(end, startsAfter: true, gameUnderWay: false), "\(end): it starts")
        check(!Rules.startsNow(end, startsAfter: false, gameUnderWay: false), "\(end): not unasked")
        check(!Rules.startsNow(end, startsAfter: true, gameUnderWay: true), "\(end): not into another game")
        check(!end.leavesItToTheStart, "\(end): nothing left for the start")
    }
    check(PlayerUpdateEnd(.skipped(.busy)) == .offline && PlayerUpdateEnd(.skipped(.noRoom)) == .noRoomForSaves && PlayerUpdateEnd(.skipped(.saves)) == .savesBusy && PlayerUpdateEnd(.failed("no")) == .stopped("no"), "a store's words")
    check(failures.filter(\.leavesItToTheStart) == [.offline, .noRoomForSaves, .savesBusy, .steam(.signIn), .steam(.notBegun), .steam(.stalled)],
          "no room and a stop halfway keep \"Update\", the rest leave it to the start")
    check(Rules.shortfall(pending: 5, free: 4) == 1 && Rules.shortfall(pending: 5, free: 5) == nil && Rules.shortfall(pending: 0, free: 0) == nil, "room")
    var staged = UpdateState(flags: 6, toDownload: 1_000, downloaded: 400)
    (staged.toStage, staged.staged) = (9_000, 1_000)
    check(Rules.needs(staged, pending: 600) == 8_000 && Rules.needs(nil, pending: 600) == 600 && Rules.needs(nil, pending: nil) == 0, "what Steam unpacks counts, not only what it downloads")
    check(Rules.percent(0.386) == 38 && Rules.percent(1.4) == 100 && Rules.percent(-1) == 0 && Rules.percent(nil) == nil, "whole percent")
}

// MARK: - One Steam update's way

let waiting = UpdateState(flags: 6, toDownload: 1000, downloaded: 0)
func loading(_ bytes: Double, flags: Int = 1026) -> UpdateState { UpdateState(flags: flags, toDownload: 1000, downloaded: bytes) }
let through = UpdateState(flags: 4, toDownload: 1000, downloaded: 1000, targetBuild: "2", build: "2")

@MainActor func steamWay() {
    typealias Facts = SteamUpdateWish.Facts
    let free = Facts(update: waiting, steamRunning: true, signedIn: true)
    func facts(_ change: (inout Facts) -> Void) -> Facts { var facts = free; change(&facts); return facts }

    var wish = SteamUpdateWish()
    check(wish.look(free, now: start) == .begin, "nothing in the way: Steam starts for it")
    check(wish.look(facts { $0.askedAt = after(1) }, now: after(2)) == .wait(.steam), "asked: it waits for Steam")
    check(wish.look(facts { $0.askedAt = after(1); $0.update = loading(10) }, now: after(30)) == .loading, "Steam loads it")
    check(wish.look(facts { $0.askedAt = after(1); $0.update = through }, now: after(60)) == .done, "it's through")

    // What a restart would cut off.
    let obstacles: [(String, PlayerUpdate.Wait, (inout Facts) -> Void)] = [
        ("a game", .game, { $0.gameBusy = true }), ("Steam for Mac", .macSteam, { $0.macBusy = true }), ("a move", .move, { $0.moving = true }),
        ("another game's download", .others, { $0.others = 5 }), ("no process list", .steam, { $0.steamRunning = nil }),
        ("a save on its way", .steam, { $0.savesPending = true }), ("Steam signing in", .steam, { $0.signedIn = false }),
    ]
    for (what, wait, change) in obstacles {
        var wish = SteamUpdateWish()
        check(wish.look(facts(change), now: start) == .wait(wait), "\(what): the update waits, Steam isn't started again")
        let cleared = wish.look(free, now: after(100))
        check(cleared == .begin, "\(what) over: its turn (\(cleared))")
    }

    // Steam at another game: as long as that one gets on, and a moment longer.
    var second = SteamUpdateWish()
    for minute in 0..<60 { check(second.look(facts { $0.others = Int64(minute) }, now: after(Double(minute) * 60)) == .wait(.others), "minute \(minute): the other one loads") }
    check(second.look(free, now: after(59 * 60 + 30)) == .wait(.others), "Steam may go on to this one by itself")
    check(second.look(free, now: after(61 * 60)) == .begin, "it didn't")
    var stuck = SteamUpdateWish()
    check(stuck.look(facts { $0.others = 7 }, now: start) == .wait(.others) && stuck.look(facts { $0.others = 7 }, now: after(599)) == .wait(.others),
          "another one that says it loads")
    check(stuck.look(facts { $0.others = 7 }, now: after(661)) == .begin, "without a byte for ten minutes it holds nothing up")

    // Steam at this very game: taken as it is.
    var found = SteamUpdateWish()
    for minute in 0..<30 { check(found.look(facts { $0.update = loading(Double(minute)) }, now: after(Double(minute) * 60)) == .loading, "found loading: no restart") }
    var left = SteamUpdateWish()
    check(left.look(facts { $0.update = loading(40); $0.steamRunning = false }, now: start) == .begin, "the mark of a Steam that has ended says nothing")
    check(left.look(facts { $0.update = loading(40, flags: 1026 | 512) }, now: start) == .begin, "nor beside \"paused\"")
    var putOff = SteamUpdateWish()
    check(putOff.look(facts { $0.update = loading(40) }, now: start) == .loading, "put off halfway looks like loading")
    check(putOff.look(facts { $0.update = loading(40) }, now: after(301)) == .begin, "but not for five minutes without a byte")

    // It never hangs.
    var never = SteamUpdateWish()
    let asked = facts { $0.askedAt = start }
    check(never.look(asked, now: start) == .wait(.steam) && never.look(asked, now: after(299)) == .wait(.steam), "Steam has five minutes to begin")
    check(never.look(facts { $0.askedAt = start; $0.gameBusy = true }, now: after(299)) == .wait(.game), "a game in between")
    check(never.look(asked, now: after(400)) == .wait(.steam) && never.look(asked, now: after(699)) == .wait(.steam), "the five minutes begin anew after it")
    check(never.look(asked, now: after(700)) == .failed(.notBegun), "then it's given up")
    var client = SteamUpdateWish()
    for minute in 0..<12 { check(client.look(facts { $0.askedAt = start; $0.clientUpdating = true }, now: after(Double(minute) * 60)) == .wait(.steam), "Steam updates itself: that doesn't count") }
    var signIn = SteamUpdateWish()
    check(signIn.look(facts { $0.askedAt = start; $0.asksSignIn = true }, now: after(20)) == .failed(.signIn), "a sign-in is the player's")
    var room = SteamUpdateWish()
    check(room.look(facts { $0.noRoom = true }, now: start) == .begin, "no room in an earlier try: it's tried again")
    check(room.look(facts { $0.noRoom = true; $0.askedAt = after(1) }, now: after(40)) == .failed(.noRoom), "no room in this one")
    var standing = SteamUpdateWish()
    let stands = facts { $0.askedAt = start; $0.update = loading(500) }
    check(standing.look(stands, now: start) == .loading && standing.look(stands, now: after(899)) == .loading, "begun, no byte more: a quarter of an hour")
    check(standing.look(stands, now: after(901)) == .failed(.stalled), "then it's given up")
    var down = SteamUpdateWish()
    check((0..<3).allSatisfy { down.look(free, now: after(Double($0))) == .begin } && down.look(free, now: after(3)) == .failed(.notBegun),
          "a Steam that doesn't start is asked three times")
    var unread = SteamUpdateWish()
    check(unread.look(facts { $0.update = nil; $0.askedAt = start }, now: start) == .wait(.steam)
          && unread.look(facts { $0.update = nil; $0.askedAt = start }, now: after(301)) == .failed(.notBegun), "an unreadable manifest ends too")

    // Whatever stays as it is for an hour: it's over, or something the player sees is in the way.
    for seed in 0..<400 {
        var random = WorldRandom(UInt64(seed))
        func coin() -> Bool { random.below(2) == 0 }
        var fixed = Facts(update: random.pick([nil, waiting, loading(5), loading(5, flags: 1538), through]), noRoom: coin(),
                          steamRunning: random.pick([true, false]), signedIn: coin(), asksSignIn: coin(), others: random.pick([nil, 9]))
        var wish = SteamUpdateWish()
        var last = SteamUpdateWish.Step.begin
        for second in stride(from: 0.0, through: 3600, by: 20) {
            last = wish.look(fixed, now: after(second))
            if last == .begin, coin() { fixed.askedAt = after(second) }
            if case .failed = last { break }
            if last == .done { break }
        }
        var over = last == .done
        if case .failed = last { over = true }
        check(over, "seed \(seed): still \(last) after an hour of \(fixed)")
    }
}

// MARK: - Steam's manifests

func manifest(_ appID: Int, _ name: String, flags: Int = 6, behavior: String = "0", date: String = "0", result: String = "0") -> String {
    """
    "AppState"
    {
    \t"appid"\t\t"\(appID)"
    \t"name"\t\t"\(name)"
    \t"StateFlags"\t\t"\(flags)"
    \t"installdir"\t\t"\(name)"
    \t"UpdateResult"\t\t"\(result)"
    \t"BytesToDownload"\t\t"1000"
    \t"AutoUpdateBehavior"\t\t"\(behavior)"
    \t"ScheduledAutoUpdate"\t\t"\(date)"
    }

    """
}

@MainActor func manifests() {
    let later = "\(Int(start.timeIntervalSince1970) + 9 * 86_400)", over = "\(Int(start.timeIntervalSince1970) - 60)"
    func asked(_ text: String) -> SteamAutoUpdate.Asked? { SteamAutoUpdate.asked(text, now: start) }
    check(asked(manifest(1, "A", date: later))?.text == manifest(1, "A", behavior: "2"), "\"2\", the later date off, every other byte as it was")
    check(asked(manifest(1, "A", flags: 1538, behavior: "1", date: later, result: "12"))
          == .init(text: manifest(1, "A", flags: 1026, behavior: "2"), before: "1",
                   changes: ["update behaviour 1 → 2", "later date \(later) → 0", "pause taken off", "last result 12 → 0"]),
          "the player pressed \"Update\": also for a paused game, and one of \"only when it starts\"")
    check(asked(manifest(1, "A", behavior: "2", date: over)) == .init(text: manifest(1, "A", behavior: "2", date: over), before: "2", changes: []),
          "a date that's over loads as it is")
    check(asked(manifest(1, "A").replacingOccurrences(of: "AutoUpdateBehavior", with: "Other")) == nil && asked(String(manifest(1, "A").dropLast(4))) == nil,
          "no such key, a cut-off file: untouched")
    check(SteamAutoUpdate.restored(manifest(1, "A", behavior: "2"), to: "1") == manifest(1, "A", behavior: "1")
          && SteamAutoUpdate.restored(manifest(1, "A", behavior: "3"), to: "1") == nil, "put back, unless the player has set another since")

    let root = FileManager.default.temporaryDirectory.appendingPathComponent("playerupdates-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let lib = root.appendingPathComponent("steamapps"), drive = root.appendingPathComponent("drive/steamapps")
    func file(_ appID: Int, in folder: URL) -> URL { folder.appendingPathComponent("appmanifest_\(appID).acf") }
    func write(_ text: String, _ appID: Int, in folder: URL) { try? text.write(to: file(appID, in: folder), atomically: true, encoding: .utf8) }
    func read(_ appID: Int, in folder: URL) -> String? { try? String(contentsOf: file(appID, in: folder), encoding: .utf8) }
    for folder in [lib, drive] { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    let defaults = TestDefaults.suite("wishes")
    func apply(_ wanted: Set<Int>, _ libraries: [URL] = [lib, drive], background: Bool = false) -> [String] {
        SteamUpdateWishes.apply(wanted, in: libraries, now: start, background: background, defaults: defaults)
    }
    var before: [String: String] { defaults.dictionary(forKey: SteamUpdateWishes.beforeKey) as? [String: String] ?? [:] }

    write(manifest(1, "Anno", date: later), 1, in: lib)
    write(manifest(2, "Other", date: later), 2, in: lib)
    write(manifest(3, "Mine", flags: 518, behavior: "1"), 3, in: drive)
    var lines = apply([1, 3])
    check(read(1, in: lib) == manifest(1, "Anno", behavior: "2") && read(3, in: drive) == manifest(3, "Mine", flags: 6, behavior: "2"), "the wanted ones, in every library")
    check(read(2, in: lib) == manifest(2, "Other", date: later), "nobody else's")
    check(before == ["1": "0", "3": "1"], "what they had is kept: \(before)")
    check(lines.count == 2 && lines[0].contains("Anno") && lines[0].contains("later date \(later) → 0") && lines[1].contains("pause taken off"), "the log names each change: \(lines)")
    check(apply([1, 3]).allSatisfy { $0.contains("had it so already") } && before == ["1": "0", "3": "1"], "a second start of Steam changes nothing, and forgets nothing")

    // The update of the first is through; the drive with the third is unplugged.
    lines = apply([], [lib])
    check(read(1, in: lib) == manifest(1, "Anno") && before == ["3": "1"], "the old value is back, a drive that's away waits: \(before)")
    check(lines == ["Updates: Anno has its own update behaviour back (2 → 0)"], "said in the log: \(lines)")
    check(apply([], [lib]).isEmpty, "once")
    _ = apply([])
    check(read(3, in: drive) == manifest(3, "Mine", behavior: "1") && before.isEmpty, "the drive is back, its value too")

    // With the switch on a "0" is "2" anyway; the player's own "1" goes back all the same.
    write(manifest(1, "Anno"), 1, in: lib)
    write(manifest(3, "Mine", behavior: "3"), 3, in: drive)
    _ = apply([1, 3], background: true)
    _ = apply([], background: true)
    check(read(1, in: lib) == manifest(1, "Anno", behavior: "2") && read(3, in: drive) == manifest(3, "Mine", behavior: "3") && before.isEmpty, "with the switch on")
    check(defaults.stringArray(forKey: SteamAutoUpdate.atOnceKey) == ["1"], "and goes back once the switch is off")

    // What Steam loads besides.
    let game = Game(appID: 1, name: "Anno", bottle: Bottle(name: "t", url: root), steamRoot: root, steamExeWindowsPath: "",
                    installDir: lib.appendingPathComponent("common/Anno"), sizeOnDisk: 1)
    var look = SteamUpdateWishes.look(game, in: [lib, drive])
    check(look.update?.isPending == true && !look.noRoom && look.others == nil, "waits, and nothing else loads")
    write(manifest(2, "Other", flags: 1026), 2, in: lib)
    write(manifest(4, "New", flags: 1538), 4, in: lib)
    look = SteamUpdateWishes.look(game, in: [lib, drive])
    check(look.others == 0, "another one loads; a paused one doesn't")
    write(manifest(1, "Anno", flags: 1030, result: "12"), 1, in: lib)
    look = SteamUpdateWishes.look(game, in: [lib, drive])
    check(look.update?.isRunning == true && look.noRoom && look.others == nil, "it loads itself: the others aren't looked at")

    // Which start of Steam has them.
    SteamUpdateWishes.want(77, true)
    check(SteamUpdateWishes.needsStart && SteamUpdateWishes.askedAt(77) == nil, "wanted: Steam has to start")
    SteamUpdateWishes.applyBeforeStart(steamRoot: root, bottle: Bottle(name: "t", url: root), now: start)
    check(!SteamUpdateWishes.needsStart && SteamUpdateWishes.askedAt(77) == start, "it had its start, also without a manifest: no second one for nothing")
    SteamUpdateWishes.want(77, false)
    check(SteamUpdateWishes.askedAt(77) == nil, "forgotten")
}

// MARK: - The updater

@MainActor final class FakeStores: PlayerUpdateWork {
    var asked: [String] = []
    var busy: Set<Provider> = []
    var outcomes: [GameID: StoreUpdate] = [:]
    var hear: [GameID: @MainActor (Double?) -> Void] = [:]
    var facts: [GameID: SteamUpdateWish.Facts] = [:]
    var ended: [(update: PlayerUpdate, end: PlayerUpdateEnd)] = []
    var awake: String?
    /// During the library's look after an update.
    var duringLook: (() -> Void)?

    func storeBusy(_ provider: Provider) -> Bool { busy.contains(provider) }
    func loadUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate {
        asked.append("load \(id.id)")
        hear[id] = progress
        while true {
            if Task.isCancelled { asked.append("cancelled \(id.id)"); return .skipped(.offline) }
            if let outcome = outcomes.removeValue(forKey: id) { return outcome }
            try? await Task.sleep(for: .milliseconds(1))
        }
    }
    func updateStopped(_ id: GameID) async { asked.append("stopped \(id.id)") }
    func steamUpdateFacts(for id: GameID) async -> SteamUpdateWish.Facts { facts[id] ?? .init() }
    func startSteamForUpdates() async {
        asked.append("steam starts")
        for id in facts.keys { facts[id]?.askedAt = start }
    }
    func wantSteamUpdate(_ id: GameID, _ wanted: Bool) { asked.append("\(wanted ? "want" : "drop") \(id.id)") }
    func updateOver(_ id: GameID) async { asked.append("look \(id.id)"); duringLook?() }
    func updateEnded(_ update: PlayerUpdate, _ end: PlayerUpdateEnd) { ended.append((update, end)) }
    func keepAwake(playerUpdate name: String?) { awake = name }
}

@MainActor func updater(_ work: FakeStores) -> PlayerUpdater {
    let updater = PlayerUpdater()
    updater.work = work
    updater.now = { start }
    updater.log = { _ in }
    updater.pause = .milliseconds(1)
    return updater
}

@MainActor func stores() async {
    let work = FakeStores(), updates = updater(work)
    let a = GameID.epic("a"), b = GameID.epic("b"), c = GameID.gog("c")
    updates.begin(a, name: "Alan", startsAfter: false)
    check(updates.update(of: a)?.phase == .loading(nil) && work.awake == "Alan", "at once, the Mac awake")
    updates.begin(b, name: "Bully", startsAfter: true)
    updates.begin(c, name: "Cuphead", startsAfter: false)
    updates.begin(a, name: "Alan", startsAfter: true)
    await until { work.asked.count >= 2 && updates.update(of: b)?.phase == .waiting(.others) }
    check(work.asked.sorted() == ["load a", "load c"], "one at a time in a store, the stores side by side, none twice: \(work.asked)")
    check(updates.update(of: b)?.phase == .waiting(.others) && updates.update(of: a)?.startsAfter == false, "Epic's second waits its turn")

    // Progress: nothing is said for less than a whole percent.
    var published = 0
    let watch = updates.$updates.dropFirst().sink { _ in published += 1 }
    for step in 0...100 { work.hear[a]?(0.38 + Double(step) / 20_000) }
    check(updates.update(of: a)?.phase == .loading(38) && published == 1, "a hundred looks within one percent redraw once: \(published)")
    watch.cancel()

    work.outcomes[a] = .updated
    await until { !work.ended.isEmpty }
    check(work.ended.map(\.end) == [.updated] && work.ended[0].update.startsAfter == false && updates.update(of: a) == nil, "through, no start wanted")
    check(work.asked.contains("look a"), "the library looks before the button changes")
    await until { work.asked.contains("load b") }
    check(work.asked.contains("load b"), "then the next")

    // A press while the library looks counts.
    work.duringLook = { updates.setStartsAfter(b, false) }
    work.outcomes[b] = .updated
    await until { work.ended.count == 2 }
    check(work.ended.last?.update.id == b && work.ended.last?.update.startsAfter == false, "taken back at the last moment")
    work.duringLook = nil

    // It fails: the button is free again, and offers the start.
    work.outcomes[c] = .skipped(.offline)
    await until { work.ended.count == 3 }
    check(work.ended.last?.end == .offline && !updates.isActive && updates.gaveUp[c] == .offline && work.awake == nil, "out of reach: free again, the Mac may sleep")
    check(updates.takeGaveUp(c) == .offline && updates.gaveUp[c] == nil, "the start takes it, then \"Update\" again")

    // Called off.
    updates.begin(a, name: "Alan", startsAfter: true)
    await until { work.asked.filter { $0 == "load a" }.count == 2 }
    await updates.callOff(a)
    check(work.asked.suffix(2) == ["cancelled a", "stopped a"] && !updates.isActive && !updates.runsTools && work.ended.count == 3, "called off: its tool gone, no start")
    updates.begin(a, name: "Alan", startsAfter: false)
    check(updates.isActive, "and it can begin again")
    await updates.callOff(a)

    // The store has another download of the player's: it waits as long as that takes. "busy" with nothing of ours ends.
    work.busy = [.epic]
    work.asked = []
    updates.begin(a, name: "Alan", startsAfter: false)
    await ModelWorld.settle(60)
    check(work.asked.isEmpty && updates.update(of: a)?.phase == .waiting(.others), "a download of the store's goes first")
    work.busy = []
    await until { !work.asked.isEmpty }
    check(work.asked == ["load a"], "then this one")
    let count = work.ended.count
    for _ in 0..<PlayerUpdater.busyTries {
        await until { work.outcomes.isEmpty }
        work.outcomes[a] = .skipped(.busy)
    }
    await until { work.ended.count > count }
    check(work.ended.last?.end == .offline && !updates.isActive, "always busy: it doesn't hang")
}

@MainActor func steam() async {
    let work = FakeStores(), updates = updater(work)
    let a = GameID.steam(10), b = GameID.steam(11), epic = GameID.epic("e")
    var clock = start
    updates.now = { clock }
    updates.pause = .seconds(600)  // looked at by hand
    let free = SteamUpdateWish.Facts(update: waiting, steamRunning: true, signedIn: true)
    work.facts[a] = free
    work.facts[a]?.gameBusy = true
    work.facts[b] = free
    work.facts[b]?.gameBusy = true
    updates.begin(a, name: "Anno", startsAfter: false)
    updates.begin(b, name: "Blade", startsAfter: true)
    updates.begin(epic, name: "Epos", startsAfter: false)
    await updates.lookAtSteam()
    check(updates.update(of: a)?.phase == .waiting(.game) && !work.asked.contains("steam starts") && updates.holdsSteam, "a game runs: Steam stays as it is, the update waits")
    await until { work.asked.contains("load e") }
    check(work.asked.contains("load e"), "Epic's goes on beside it")

    work.facts[a]?.gameBusy = false
    work.facts[b]?.gameBusy = false
    await updates.lookAtSteam()
    check(work.asked.filter { $0 == "steam starts" }.count == 1, "the game is over: one start of Steam for both")
    work.facts[a]?.update = loading(380)
    work.facts[b]?.others = 380
    clock = after(30)
    await updates.lookAtSteam()
    check(updates.update(of: a)?.phase == .loading(38) && updates.update(of: b)?.phase == .waiting(.others), "Steam at the first, the second waits")
    // Unpacked files leave their folder at the end: never back.
    work.facts[a]?.update = loading(100)
    await updates.lookAtSteam()
    check(updates.update(of: a)?.phase == .loading(38), "never back")

    work.facts[a]?.update = through
    work.facts[b]?.others = nil
    work.facts[b]?.update = loading(500)
    await updates.lookAtSteam()
    check(work.ended.last?.update.id == a && work.ended.last?.end == .updated && work.asked.contains("drop 10"), "the first is through and wanted no more")
    check(updates.update(of: b)?.phase == .loading(50), "Steam went on to the second by itself")
    work.facts[b]?.noRoom = true
    await updates.lookAtSteam()
    check(work.ended.last?.end == .steam(.noRoom) && !updates.holdsSteam && updates.gaveUp[b] == nil, "no room: over, \"Update\" stays")
    check(work.asked.filter { $0 == "steam starts" }.count == 1, "all with one start of Steam")

    // Never begun: given up, the start is offered.
    work.facts[a] = free
    updates.begin(a, name: "Anno", startsAfter: true)
    await updates.lookAtSteam()
    await updates.lookAtSteam()
    // The lid is shut for a night: that isn't Steam's time.
    clock = after(30_000)
    await updates.lookAtSteam()
    check(updates.update(of: a)?.phase == .waiting(.steam) && work.ended.last?.update.id == b, "a night's sleep isn't five minutes of Steam doing nothing")
    for _ in 0..<7 {
        clock.addTimeInterval(50)
        await updates.lookAtSteam()
    }
    check(work.ended.last?.end == .steam(.notBegun) && updates.gaveUp[a] == .steam(.notBegun) && !updates.holdsSteam, "Steam doesn't begin: the button offers the start")
    await updates.callOff(epic)
}

/// The background has the very game: its load goes on as the player's.
@MainActor func handOver() async {
    @MainActor final class Background: UpdateWork {
        var updatesEnabled = true
        var updateConditions = UpdatePlanner.Conditions()
        var updateCandidates = [UpdatePlanner.Candidate(id: .epic("a"), name: "Alan")]
        var asked: [String] = []
        var hear: (@MainActor (Double?) -> Void)?
        var outcome: StoreUpdate?
        func checkForUpdates() async {}
        func runUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate {
            asked.append("update \(id.id)")
            hear = progress
            progress(0.2)
            while outcome == nil {
                if Task.isCancelled { asked.append("cancelled \(id.id)"); return .skipped(.offline) }
                try? await Task.sleep(for: .milliseconds(1))
            }
            return outcome!
        }
        func updateStopped(_ id: GameID) async { asked.append("stopped \(id.id)") }
        func updateFinished(_ id: GameID) { asked.append("finished \(id.id)") }
        func keepAwake(updating name: String?) {}
    }
    let work = Background(), background = BackgroundUpdater()
    background.work = work
    background.now = { start }
    background.log = { _ in }
    await background.look()
    await background.look()
    await until { work.hear != nil }
    check(background.isUpdating, "the background loads it")
    check(background.handOver(.epic("b"), progress: { _ in }) == nil, "another game isn't taken over")
    var heard: [Double?] = []
    let load = background.handOver(.epic("a")) { heard.append($0) }
    check(load != nil && heard == [0.2] && !background.isUpdating && background.updating == nil, "taken over where it stands: \(heard)")
    work.hear?(0.5)
    check(heard == [0.2, 0.5], "the player's button hears the rest")
    work.updateConditions.userDownload = true
    await background.look()
    check(!work.asked.contains("cancelled a"), "the background doesn't call it off any more")
    work.outcome = .updated
    let outcome = await load?.value
    check(outcome == .updated && work.asked == ["update a"], "one load, its end the player's: \(work.asked)")
}

// MARK: - The real model

@MainActor func model() async {
    try? FileManager.default.removeItem(at: ModelWorld.steamapps)
    try? FileManager.default.createDirectory(at: ModelWorld.steamapps, withIntermediateDirectories: true)
    let model = LibraryModel(), work = FakeStores()
    model.playerUpdates.work = work
    model.playerUpdates.pause = .seconds(600)
    model.playerUpdates.log = { _ in }
    ModelWorld.steamGame(10, "Waits", flags: 6, toDownload: 1_000_000, lastPlayed: 1_700_000_000)
    ModelWorld.steamGame(11, "Huge", flags: 6, toDownload: 900_000_000_000_000)
    await ModelWorld.scan(model)
    guard let waits = model.allGames.first(where: { $0.appID == 10 }), let huge = model.allGames.first(where: { $0.appID == 11 }) else {
        return check(false, "the games are there")
    }
    check(model.updatesAlone(waits), "its update loads alone")
    model.reveal(waits)
    model.primaryAction()
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == false, "\"Update\" loads it")
    check(model.launchingID == nil && !GameBackdrop.isRaised && model.errorMessage == nil, "no start, no curtain")
    model.primaryAction()
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == false, "a double click is one press")
    model.playerUpdates.now = { Date().addingTimeInterval(-10) }
    model.playerUpdates.setStartsAfter(waits.gameID, false)
    model.primaryAction()
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == true && model.launchingID == nil, "again: it starts afterwards, not now")
    model.playerUpdates.setStartsAfter(waits.gameID, true)
    model.primaryAction()
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == false, "and again: not")
    model.play(waits)
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == true && model.launchingID == nil, "Play from the Dock or its own program: after the update")
    model.play(waits)
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == true, "twice doesn't take it back")
    await model.playerUpdates.callOff(waits.gameID)
    // In the library nothing under a button says it: a short word does. On its page the line there does.
    model.goLibrary()
    Toasts.shared.dismiss()
    model.perform(.play, on: waits)
    check(Toasts.shared.current?.message == L10n.t("%@ starts after its update", "Waits"), "Play in the library with an update open: it says when it starts (\(Toasts.shared.current?.message ?? "-"))")
    Toasts.shared.dismiss()
    model.perform(.play, on: waits)
    check(Toasts.shared.current != nil, "pressed again: said again, not nothing")
    Toasts.shared.dismiss()
    model.openDetail()
    model.perform(.play, on: waits)
    check(Toasts.shared.current == nil, "on its page the line under the button says it")
    check(model.playerUpdates.update(of: waits.gameID)?.startsAfter == true && model.launchingID == nil && !GameBackdrop.isRaised, "\"Play\" in the quick menu too")
    await model.playerUpdates.callOff(waits.gameID)

    model.reveal(huge)
    model.primaryAction()
    check(!model.playerUpdates.isActive && model.errorMessage?.contains("Huge") == true, "no room: said, nothing begins: \(model.errorMessage ?? "-")")
    model.errorMessage = nil
}

/// The words, in both languages: short, and the button never says "& play" for a press that only loads.
@MainActor func words() {
    for language in [AppLanguage.english, .german] {
        UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
        check(PlayerUpdateText.button(.loading(38)).contains("38"), "\(language): how far")
        for startsAfter in [false, true] {
            for wait in [PlayerUpdate.Wait.steam, .others, .move, .game, .macSteam] {
                let line = PlayerUpdateText.line(PlayerUpdate(id: .epic("a"), name: "A", phase: .waiting(wait), startsAfter: startsAfter, pressed: start))
                check(line.count < 110, "\(language): a short line: \(line)")
            }
        }
        check(PlayerUpdateText.gaveUp(.offline, provider: .epic)?.contains("Epic") == true && PlayerUpdateText.gaveUp(.stopped("x"), provider: .epic) == nil, "\(language): why")
        let noCopy = PlayerUpdateText.gaveUp(.noRoomForSaves, provider: .gog) ?? ""
        check(noCopy.contains(language == .german ? "Spielstand" : "back up your save") && !noCopy.contains("GOG"), "\(language): no room for the copy of the saves, and nothing about the store: \(noCopy)")
        let saves = PlayerUpdateText.gaveUp(.savesBusy, provider: .gog) ?? ""
        check(saves.contains(language == .german ? "Spielstand" : "Your save") && !saves.contains("GOG") && saves != noCopy, "\(language): the save is still on its way, not “GOG can't be reached”: \(saves)")
        let known = PlayerUpdateText.noRoom("A", needs: 9_000_000_000, free: 2_000_000_000), unknown = PlayerUpdateText.noRoom("A", needs: 1_000_000_000, free: 2_000_000_000)
        check(known.contains(Format.bytes(9_000_000_000)) && known.contains(Format.bytes(2_000_000_000)), "\(language): both figures: \(known)")
        check(!unknown.contains(Format.bytes(1_000_000_000)) && unknown.contains(Format.bytes(2_000_000_000)), "\(language): never less than is free: \(unknown)")
    }
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
}

@main
struct PlayerUpdatesTest {
    @MainActor static func main() async {
        ModelWorld.begin()
        presses()
        ends()
        steamWay()
        manifests()
        await stores()
        await steam()
        await handOver()
        await model()
        words()
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("✓ PlayerUpdatesTest")
    }
}

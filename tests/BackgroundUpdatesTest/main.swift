// Checks the background updates: UpdatePlanner (when to wait, what first, when again) and BackgroundUpdater (one at a
// time, stepping aside) with a stand-in for legendary and gogdl: tests/BackgroundUpdatesTest/run.sh
import Foundation

/// Writes down what was asked; an update runs until `finish` or until it's called off.
@MainActor
final class FakeWork: UpdateWork {
    var updatesEnabled = true
    var updateConditions = UpdatePlanner.Conditions()
    var updateCandidates: [UpdatePlanner.Candidate] = []
    var asked: [String] = []
    var awake: String?
    private var outcome: StoreUpdate?

    func checkForUpdates() async { asked.append("check") }

    func runUpdate(_ id: GameID, progress: @escaping @MainActor (Double?) -> Void) async -> StoreUpdate {
        asked.append("update \(id.id)")
        outcome = nil
        progress(0.425)
        while outcome == nil {
            if Task.isCancelled {
                asked.append("cancelled \(id.id)")
                return .skipped(.offline)
            }
            try? await Task.sleep(for: .milliseconds(2))
        }
        return outcome!
    }

    func updateStopped(_ id: GameID) async { asked.append("stopped \(id.id)") }
    func updateFinished(_ id: GameID) { asked.append("finished \(id.id)") }
    func keepAwake(updating name: String?) { awake = name }

    var steam: SteamUpdateFacts?
    var wakeAnswer = true
    func steamUpdateFacts() async -> SteamUpdateFacts? { steam }
    func wakeSteamForUpdates() async -> Bool {
        asked.append("wake steam")
        return wakeAnswer
    }

    var nobodyAtTheMac = true
    var mac: MacUpdateFacts?
    var lastMacUpdates: MacUpdateRound.Last?
    var beginAnswer = true
    var macLooks = 0
    func macUpdateFacts() async -> MacUpdateFacts? {
        macLooks += 1
        return mac
    }
    func beginMacUpdates() async -> Bool {
        asked.append("begin mac")
        return beginAnswer
    }
    func endMacUpdates() { asked.append("end mac") }

    func finish(_ with: StoreUpdate) { outcome = with }
}

@main
struct BackgroundUpdatesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    static func game(_ id: String, _ name: String, played: TimeInterval? = nil, free: Int64? = 500_000_000_000) -> UpdatePlanner.Candidate {
        UpdatePlanner.Candidate(id: .epic(id), name: name, lastPlayed: played.map { start.addingTimeInterval(-$0) }, free: free)
    }

    static func planner() {
        var plan = UpdatePlanner()
        let calm = UpdatePlanner.Conditions()
        check(plan.pause(calm, now: start) == nil, "plugged in, nothing going on: it may load")
        let pauses: [(String, (inout UpdatePlanner.Conditions) -> Void, UpdatePlanner.Pause)] = [
            ("battery", { $0.onBattery = true }, .battery), ("weak charger", { $0.weakCharger = true }, .charger),
            ("low power", { $0.lowPower = true }, .lowPower), ("hotspot or offline", { $0.network = false }, .network),
            ("a game", { $0.gameOrStart = true }, .game), ("the player's download", { $0.userDownload = true }, .download),
            ("options open", { $0.playerBusy = true }, .busy),
        ]
        for (name, change, expected) in pauses {
            var conditions = calm
            change(&conditions)
            check(plan.pause(conditions, now: start) == expected, "waits for \(name)")
        }

        plan.observe(UpdatePlanner.Conditions(gameOrStart: true), now: start)
        check(plan.pause(calm, now: start.addingTimeInterval(60)) == .justPlayed, "a rest right after a game")
        check(plan.pause(calm, now: start.addingTimeInterval(UpdatePlanner.restAfterGame)) == nil, "then on")

        check(plan.wantsCheck(now: start), "never asked: ask the stores")
        plan.noteCheck(now: start)
        check(!plan.wantsCheck(now: start.addingTimeInterval(3600)), "not again within the hour")
        check(plan.wantsCheck(now: start.addingTimeInterval(UpdatePlanner.checkEvery)), "again after six hours")

        let games = [game("old", "Zeta", played: 100_000), game("never", "Alpha"), game("recent", "Mid", played: 60),
                     game("never2", "Beta"), game("full", "Full", played: 1, free: 1_000_000)]
        check(plan.next(games, open: nil, now: start)?.id == .epic("recent"), "played last comes first; no room: left out")
        let gog = UpdatePlanner.Candidate(id: .gog("7"), name: "Gog Game", lastPlayed: nil, free: nil)
        check(plan.next(games + [gog], open: .epic("other"), now: start)?.id == .gog("7"), "the open page's store is left alone")
        check(plan.next(games, open: .gog("7"), now: start)?.id == .epic("recent"), "the other store goes on")
        check(plan.next(Array(games[1...1] + games[3...3]), open: nil, now: start)?.name == "Alpha", "never played: by name")
        check(plan.next([game("x", "X", free: nil)], open: nil, now: start) != nil, "free room unknown: the tool checks itself")

        for (outcome, wait) in [(StoreUpdate.updated, 6 * 3600.0), (.failed("disk"), 6 * 3600), (.skipped(.busy), 300), (.skipped(.saves), 300),
                                (.skipped(.offline), 1800), (.skipped(.noRoom), 1800)] {
            var plan = UpdatePlanner()
            plan.record(outcome, of: .epic("a"), now: start)
            check(plan.next([game("a", "A")], open: nil, now: start.addingTimeInterval(wait - 1)) == nil, "\(outcome): not before \(wait) s")
            check(plan.next([game("a", "A")], open: nil, now: start.addingTimeInterval(wait)) != nil, "\(outcome): after \(wait) s")
        }
    }

    /// Gives the updater's tasks their turns.
    @MainActor static func settle() async { try? await Task.sleep(for: .milliseconds(30)) }

    @MainActor static func runner() async {
        let work = FakeWork()
        let updater = BackgroundUpdater()
        updater.work = work
        var time = start
        updater.now = { time }
        work.updateCandidates = [game("a", "Anno", played: 10), game("b", "Borderlands", played: 20)]

        work.updatesEnabled = false
        await updater.look()
        check(work.asked.isEmpty, "switched off: nothing, not even a check")

        work.updatesEnabled = true
        await updater.look()
        check(work.asked == ["check"], "first the stores are asked")
        await updater.look()
        await settle()
        check(work.asked.last == "update a" && work.awake == "Anno" && updater.updating?.id == .epic("a") && updater.percent == 42, "then one game, the Mac awake")
        await updater.look()
        await settle()
        check(work.asked.filter { $0.hasPrefix("update") }.count == 1, "one at a time")

        work.finish(.updated)
        await settle()
        check(updater.updating == nil && updater.percent == nil && work.asked.last == "finished a" && work.awake == nil, "done: the library looks again, the Mac may sleep")

        await updater.look()
        await settle()
        check(work.asked.last == "update b", "then the next")
        work.updateConditions.gameOrStart = true
        await updater.look()
        check(Array(work.asked.suffix(2)) == ["cancelled b", "stopped b"], "a game starts: called off, and waited for")
        check(!updater.isUpdating && updater.updating == nil && work.awake == nil, "nothing under way")

        work.updateConditions.gameOrStart = false
        time = start.addingTimeInterval(60)
        await updater.look()
        await settle()
        check(!updater.isUpdating, "a rest after the game")
        time = start.addingTimeInterval(UpdatePlanner.restAfterGame + 1)
        await updater.look()
        await settle()
        check(work.asked.last == "update b", "a called-off one carries on, no penalty")

        work.updateConditions.open = .epic("other")
        await updater.look()
        check(work.asked.last == "stopped b", "a page of its store opened: it steps aside")
        await updater.look()
        await settle()
        check(!updater.isUpdating, "and isn't taken up while the page is open")
        work.updateConditions.open = nil

        await updater.look()
        await settle()
        async let first: Void = updater.stepAside()
        async let second: Void = updater.stepAside()
        _ = await (first, second)
        check(work.asked.filter { $0 == "stopped b" }.count == 3 && !updater.isUpdating, "two callers, stopped once")

        await updater.look()
        await settle()
        work.updatesEnabled = false
        await updater.look()
        check(!updater.isUpdating, "switched off during an update: called off")
        work.updatesEnabled = true

        await updater.look()
        await settle()
        work.finish(.skipped(.offline))
        await settle()
        check(!updater.isUpdating && !work.asked.suffix(1).contains("finished b"), "nothing fetched: no look at the library")
        let before = work.asked.count
        await updater.look()
        await settle()
        check(work.asked.count == before, "and not tried again at once")
    }

    static func manifest(_ id: Int, behavior: String?, eol: String = "\n", flags: Int = 4, target: Int = 100, build: Int = 100,
                         result: Int? = nil, scheduled: String? = "0") -> String {
        var lines = ["\"AppState\"", "{", "\t\"appid\"\t\t\"\(id)\"", "\t\"StateFlags\"\t\t\"\(flags)\"",
                     "\t\"buildid\"\t\t\"\(build)\"", "\t\"TargetBuildID\"\t\t\"\(target)\""]
        if let behavior { lines.append("\t\"AutoUpdateBehavior\"\t\t\"\(behavior)\"") }
        if let result { lines.append("\t\"UpdateResult\"\t\t\"\(result)\"") }
        if let scheduled { lines.append("\t\"ScheduledAutoUpdate\"\t\t\"\(scheduled)\"") }
        lines.append("}")
        return lines.joined(separator: eol) + eol
    }

    static func manifests() throws {
        let zero = manifest(11, behavior: "0")
        check(SteamAutoUpdate.immediate(zero) == manifest(11, behavior: "2"), "0 becomes 2, nothing else changes")
        check(SteamAutoUpdate.immediate(manifest(11, behavior: "0", eol: "\r\n")) == manifest(11, behavior: "2", eol: "\r\n"), "CRLF stays")
        check(SteamAutoUpdate.immediate(manifest(11, behavior: "1")) == nil, "1 (only at the start) is the player's")
        check(SteamAutoUpdate.immediate(manifest(11, behavior: "3")) == nil, "3 is left")
        check(SteamAutoUpdate.immediate(manifest(11, behavior: "2")) == nil, "2 stays 2")
        check(SteamAutoUpdate.immediate(manifest(11, behavior: nil)) == nil, "no key: unchanged")
        check(SteamAutoUpdate.immediate(String(zero.dropLast(12))) == nil, "a cut-off file: unchanged")
        check(SteamAutoUpdate.immediate("not a manifest \"AutoUpdateBehavior\" \"0\"") == nil, "garbage: unchanged")
        check(SteamAutoUpdate.immediate(zero.replacingOccurrences(of: "\t\"ScheduledAutoUpdate\"\t\t\"0\"", with: "\t\"AutoUpdateBehavior\"\t\t\"0\"")) == nil,
              "the key twice: not told which, unchanged")
        let spaced = zero.replacingOccurrences(of: "\t\"AutoUpdateBehavior\"\t\t\"0\"", with: "    \"AutoUpdateBehavior\"  \"0\"")
        check(SteamAutoUpdate.immediate(spaced) == spaced.replacingOccurrences(of: "\"0\"\n\t\"Sched", with: "\"2\"\n\t\"Sched"), "indentation as it was")

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("steamupdates-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let lib = root.appendingPathComponent("steamapps"), other = root.appendingPathComponent("second/steamapps")
        for folder in [lib, other] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        func put(_ folder: URL, _ id: Int, _ text: String) throws { try text.write(to: folder.appendingPathComponent("appmanifest_\(id).acf"), atomically: true, encoding: .utf8) }
        func read(_ folder: URL, _ id: Int) -> String? { try? String(contentsOf: folder.appendingPathComponent("appmanifest_\(id).acf"), encoding: .utf8) }
        try put(lib, 1, zero); try put(lib, 2, manifest(2, behavior: "1")); try put(other, 3, manifest(3, behavior: "0", eol: "\r\n"))
        try put(lib, 4, String(zero.dropLast(12))); try put(lib, 5, zero)
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: lib.appendingPathComponent("appmanifest_5.acf").path)
        try Data([0xFF, 0xFE, 0x22]).write(to: lib.appendingPathComponent("appmanifest_6.acf"))
        try "x".write(to: lib.appendingPathComponent("other.txt"), atomically: true, encoding: .utf8)

        let settings = TestDefaults.suite("atonce")
        var remembered: Set<String> { Set(settings.stringArray(forKey: SteamAutoUpdate.atOnceKey) ?? []) }
        check(SteamAutoUpdate.apply(to: [lib, other], steamRunning: true, defaults: settings) == .init() && read(lib, 1) == zero, "Steam runs: nothing written")
        let off = UserDefaults.standard.bool(forKey: "backgroundUpdates")
        check(!off, "the switch is off by default")
        SteamAutoUpdate.applyBeforeStart(steamRoot: root, bottle: Bottle(name: "t", url: root), steamRunning: false, enabled: false, defaults: settings)
        check(read(lib, 1) == zero, "switch off: nothing written")
        check(SteamAutoUpdate.apply(to: [lib, other], steamRunning: false, defaults: settings) == .init(atOnce: 2), "two libraries: two changed")
        check(read(lib, 1) == manifest(11, behavior: "2") && read(other, 3) == manifest(3, behavior: "2", eol: "\r\n"), "set, line ends kept")
        check(read(lib, 2) == manifest(2, behavior: "1") && read(lib, 4) == String(zero.dropLast(12)), "1 and a broken file stay")
        check(read(lib, 5) == zero, "a read-only file stays")
        check(SteamAutoUpdate.apply(to: [lib, other], steamRunning: false, defaults: settings) == .init(), "a second time: nothing to do")

        // A removed game is forgotten: loaded again, "update at once" in its new manifest is the player's own.
        SteamAutoUpdate.remember("8", defaults: settings)
        SteamAutoUpdate.forget(8, defaults: settings)
        check(remembered == ["1", "3"], "the one removed goes, the others stay: \(remembered)")
        let engine = (try? String(contentsOfFile: "Sources/Nightforge/Engine.swift", encoding: .utf8)) ?? ""
        let removal = engine.components(separatedBy: "static func uninstall(appID: Int").last?.components(separatedBy: "static func removeGameFiles").first ?? ""
        check(removal.components(separatedBy: "static func removeGame(").first?.contains("SteamAutoUpdate.forget(appID)") == true
              && !(removal.components(separatedBy: "static func removeGame(").last ?? "").contains("forget(appID)\n"), "only with this Steam's game, not with its Mac version")

        // The switch goes off: what it set goes back, and only that.
        check(remembered == ["1", "3"], "the two it set are remembered: \(remembered)")
        check(SteamAutoUpdate.giveBack(in: [lib], wanted: [1], defaults: settings) == 0 && remembered == ["1", "3"],
              "one the player wants updated now keeps its 2, one on a drive that's away waits")
        check(SteamAutoUpdate.giveBack(in: [lib], defaults: settings) == 1 && read(lib, 1) == zero && remembered == ["3"], "0 again, every other byte as it was")
        try put(other, 3, manifest(3, behavior: "1", eol: "\r\n"))
        check(SteamAutoUpdate.giveBack(in: [lib, other], defaults: settings) == 0 && read(other, 3) == manifest(3, behavior: "1", eol: "\r\n") && remembered.isEmpty,
              "the player has set another meanwhile: that stays, and is forgotten")
        check(SteamAutoUpdate.giveBack(in: [lib, other], defaults: settings) == 0 && read(lib, 2) == manifest(2, behavior: "1"), "then nothing more")

        let own = [lib], mac = [lib, other]
        check(SteamAutoUpdate.libraries(windows: [lib, other], mac: mac).isEmpty && SteamAutoUpdate.libraries(windows: own, mac: [other]) == own,
              "a library Steam for Mac lists too isn't touched")

        check(SteamAutoUpdate.standing(in: [lib]) == .nothing, "nothing waits")
        try put(lib, 7, manifest(7, behavior: "2", flags: 6))
        check(SteamAutoUpdate.standing(in: [lib]) == .waiting, "StateFlags & 2: waits")
        try FileManager.default.removeItem(at: lib.appendingPathComponent("appmanifest_7.acf"))
        try put(lib, 8, manifest(8, behavior: "2", target: 200, build: 100))
        check(SteamAutoUpdate.standing(in: [lib]) == .waiting, "another target build: waits")
        // 1030: Steam loads it (started, installed, update required). The game stays installed meanwhile: KeepAwake sees no download.
        try put(other, 9, manifest(9, behavior: "2", flags: 1030, target: 200))
        check(SteamAutoUpdate.standing(in: [lib, other]) == .loading && SteamAutoUpdate.standing(in: [other, lib]) == .loading, "one loads: that counts")
        try put(lib, 8, manifest(8, behavior: "2", target: 0, build: 100))
        check(SteamAutoUpdate.standing(in: [lib]) == .nothing, "target 0: nothing")
        // What Steam doesn't load by itself is nothing to wait for, or a round would hold it for six hours, hour after hour.
        for (id, text, what) in [(20, manifest(20, behavior: "2", flags: 518, target: 200), "paused (512)"),
                                 (21, manifest(21, behavior: "2", flags: 1542, target: 200), "paused while loading"),
                                 (22, manifest(22, behavior: "2", flags: 6, target: 200, result: 12), "out of room"),
                                 (23, manifest(23, behavior: "1", flags: 6, target: 200), "only when the game starts"),
                                 (24, manifest(24, behavior: "2", flags: 1026, target: 200), "not installed yet")] {
            try put(lib, id, text)
            check(SteamAutoUpdate.standing(in: [lib]) == .nothing, "\(what): not waited for")
        }
        try put(lib, 25, manifest(25, behavior: "2", flags: 6, target: 200, result: 0))
        check(SteamAutoUpdate.standing(in: [lib]) == .waiting, "beside them one that Steam will load: waits")

        // A date Steam put an update off to: it loads nothing before, so nothing is waited for (20.12.: nine hours held for one).
        let now = Date(), future = "\(Int(now.timeIntervalSince1970) + 290_264)", past = "\(Int(now.timeIntervalSince1970) - 5)"
        for id in [7, 8, 9, 20, 21, 22, 23, 24, 25] { try? FileManager.default.removeItem(at: lib.appendingPathComponent("appmanifest_\(id).acf")) }
        try? FileManager.default.removeItem(at: other.appendingPathComponent("appmanifest_9.acf"))
        func standing(_ scheduled: String?, flags: Int = 6) -> SteamAutoUpdate.Standing {
            try? put(lib, 30, manifest(30, behavior: "2", flags: flags, target: 200, scheduled: scheduled))
            return SteamAutoUpdate.standing(in: [lib], now: now)
        }
        check(standing(future) == .nothing, "put off to a date to come: nothing to wait for")
        check(standing(past) == .waiting && standing("0") == .waiting && standing(nil) == .waiting, "a date that's over, 0, none: waits")
        check(standing(future, flags: 1030) == .loading, "loading now: loading, whatever the date")
    }

    /// A date Steam put an update off to before holds under "2" as well (21.12., content_log), so it goes too.
    static func dates() throws {
        let now = start, soon = "\(Int(start.timeIntervalSince1970) + 1)", late = "\(Int(start.timeIntervalSince1970) + 780_000)"
        let over = "\(Int(start.timeIntervalSince1970) - 1)"
        func undated(_ text: String) -> String? { SteamAutoUpdate.undated(text, now: now) }
        func waiting(_ behavior: String?, _ scheduled: String?, eol: String = "\n", flags: Int = 6, result: Int? = nil) -> String {
            manifest(31, behavior: behavior, eol: eol, flags: flags, target: 200, result: result, scheduled: scheduled)
        }
        check(undated(waiting("2", late)) == waiting("2", "0"), "on 2, an update waits, a date to come: 0, nothing else changes")
        check(undated(waiting("2", soon, eol: "\r\n")) == waiting("2", "0", eol: "\r\n"), "CRLF stays")
        check(undated(waiting("2", over)) == nil && undated(waiting("2", "0")) == nil && undated(waiting("2", nil)) == nil,
              "a date that's over, none, no key: unchanged")
        check(undated(waiting("2", "later")) == nil && undated(waiting("2", "")) == nil, "no number: unchanged")
        for behavior in ["0", "1", "3", nil] {
            check(undated(waiting(behavior, late)) == nil,
                  "\(behavior ?? "no key"): its date stays")
        }
        check(undated(waiting("2", late, flags: 518)) == nil
              && SteamAutoUpdate.immediate(waiting("0", late, flags: 518)) == nil, "paused (512): not touched at all")
        let idle = manifest(31, behavior: "2", scheduled: late)
        check(undated(idle) == manifest(31, behavior: "2"), "on 2 with no update open: the date goes too (it would hold the next one)")
        check(undated(manifest(31, behavior: "2", scheduled: over)) == nil, "no update open, a date that's over: stays")
        check(undated(waiting("2", late).replacingOccurrences(of: "\t\"appid\"", with: "\t\"ScheduledAutoUpdate\"\t\t\"\(late)\"\n\t\"appid\"")) == nil,
              "the date twice: not told which, unchanged")
        check(undated(String(waiting("2", late).dropLast(3))) == nil, "a cut-off file: unchanged")
        let spaced = waiting("2", late).replacingOccurrences(of: "\t\"ScheduledAutoUpdate\"\t\t", with: "    \"scheduledautoupdate\" ")
        check(undated(spaced) == spaced.replacingOccurrences(of: late, with: "0"), "indentation and case as they were")

        let lib = FileManager.default.temporaryDirectory.appendingPathComponent("steamdates-\(UUID().uuidString)/steamapps")
        defer { try? FileManager.default.removeItem(at: lib.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: lib, withIntermediateDirectories: true)
        func file(_ id: Int) -> URL { lib.appendingPathComponent("appmanifest_\(id).acf") }
        func read(_ id: Int) -> String? { try? String(contentsOf: file(id), encoding: .utf8) }
        let settings = TestDefaults.suite("dates")
        let texts = [1: waiting("0", late), 2: waiting("2", late), 3: waiting("0", "0"), 4: waiting("1", late), 5: waiting("3", late),
                     6: waiting("0", late, flags: 518), 7: waiting("2", late, flags: 518), 8: idle, 9: waiting("2", late)]
        for (id, text) in texts { try text.write(to: file(id), atomically: true, encoding: .utf8) }
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: file(9).path)
        check(SteamAutoUpdate.apply(to: [lib], steamRunning: true, now: now, defaults: settings) == .init() && texts.allSatisfy { read($0.key) == $0.value },
              "Steam runs: no date touched")
        let applied = SteamAutoUpdate.apply(to: [lib], steamRunning: false, now: now, defaults: settings)
        check(applied == .init(atOnce: 2, undated: 3), "two set to 2, three dates gone: \(applied)")
        check(read(1) == waiting("2", "0") && read(2) == waiting("2", "0") && read(3) == waiting("2", "0") && read(8) == manifest(31, behavior: "2"),
              "both in one go, the one that's due, and the one with no update open")
        check([4, 5, 6, 7, 9].allSatisfy { read($0) == texts[$0] }, "1, 3, paused and read-only stay byte for byte")
        check(SteamAutoUpdate.apply(to: [lib], steamRunning: false, now: now, defaults: settings) == .init(), "a second time: nothing to do")

        check(SteamAutoUpdate.Applied().lines.isEmpty, "nothing done: no line")
        check(SteamAutoUpdate.Applied(atOnce: 1, undated: 2).lines == ["Updates: 1 Steam game set to update at once, before Steam starts",
                                                                     "Updates: Steam's later update date set to 0 for 2 games, before Steam starts"],
              "the log tells both numbers")
        check(SteamAutoUpdate.Applied(undated: 1).lines == ["Updates: Steam's later update date set to 0 for 1 game, before Steam starts"], "dates alone")
    }

    static func steamRound() {
        typealias Round = SteamUpdateRound
        func look(_ round: inout Round, _ seconds: TimeInterval, _ standing: SteamAutoUpdate.Standing, asleep: Bool = false, macOpen: Bool = false) -> Round.Step {
            round.look(now: start.addingTimeInterval(seconds), asleep: asleep, macOpen: macOpen, standing: standing)
        }
        var round = Round()
        check(round.needsFacts(now: start), "never looked: needs the facts")
        check(look(&round, 0, .waiting, asleep: true, macOpen: true) == .none, "Steam for Mac open: the sleeping Steam isn't woken")
        check(look(&round, 0, .nothing, asleep: true) == .wake, "asleep, never looked: wake")
        check(look(&round, 300, .nothing) == .hold, "held for its look")
        check(look(&round, Round.lookFor, .nothing) == .over(waiting: false), "nothing waits: over after the look")
        check(look(&round, 3600, .nothing) == .none, "not again within six hours")
        check(look(&round, UpdatePlanner.checkEvery + 700, .nothing) == .begin, "after six hours: a look, Steam being up")

        // Waiting alone holds nothing: Steam isn't loading, so the look is over after ten minutes.
        var waits = Round()
        _ = look(&waits, 0, .waiting)
        check(look(&waits, Round.lookFor - 1, .waiting) == .hold, "an update waits: the look goes on for ten minutes")
        check(look(&waits, Round.lookFor, .waiting) == .over(waiting: true), "waiting, never loading: over after ten minutes")
        check(look(&waits, Round.lookFor + 60, .waiting) == .none, "then rested")
        check(look(&waits, Round.retryEvery + Round.lookFor, .waiting) == .begin, "a waiting update: again after an hour")
        check(waits.release(now: start) && !waits.holding && !waits.release(now: start), "the gate closes: released once")

        // Loading holds, up to the longest; the gap between two games doesn't end it.
        var loading = Round()
        _ = look(&loading, 0, .loading)
        check(look(&loading, 3 * 3600, .loading) == .hold, "Steam loads: held on")
        check(look(&loading, 3 * 3600 + 5 * 60, .waiting) == .hold, "the next game waits a few minutes: held")
        check(look(&loading, 3 * 3600 + 8 * 60, .loading) == .hold, "and loads: held")
        check(look(&loading, Round.longest, .loading) == .over(waiting: true), "not for ever")
        check(look(&loading, Round.longest + 60, .loading) == .none, "then rested")
        var gap = Round()
        _ = look(&gap, 0, .loading)
        check(look(&gap, 60, .loading) == .hold && look(&gap, 60 + Round.lookFor, .waiting) == .over(waiting: true),
              "loading stopped for ten minutes: over")
        var delayed = Round()
        _ = look(&delayed, 0, .nothing)
        check(look(&delayed, 3 * 60, .nothing) == .hold && look(&delayed, Round.lookFor, .nothing) == .over(waiting: false),
              "an update put off to a date to come: nothing waits, a look of ten minutes")
    }

    @MainActor static func steamRunner() async {
        let work = FakeWork()
        let updater = BackgroundUpdater()
        var lines: [String] = []
        updater.work = work
        updater.log = { lines.append($0) }
        var time = start
        updater.now = { time }
        work.steam = SteamUpdateFacts(asleep: true, macOpen: false, updates: .nothing)
        await updater.look()  // the stores are asked first
        await updater.look()
        check(work.asked == ["check", "wake steam"] && updater.holdsSteam && lines.count == 1 && lines[0].hasPrefix("Updates: Steam wakes"), "asleep: woken, written down")

        work.steam = SteamUpdateFacts(asleep: false, macOpen: false, updates: .waiting)
        await updater.look()
        check(work.awake == nil && updater.holdsSteam, "an update waits, nothing loads: Steam stays up, the Mac may sleep")
        work.steam?.updates = .loading
        await updater.look()
        check(work.awake == "Steam" && updater.holdsSteam, "Steam loads it: the Mac stays awake")
        work.steam?.updates = .waiting
        await updater.look()
        check(work.awake == nil && updater.holdsSteam, "it stopped loading: the Mac may sleep")
        work.steam?.updates = .loading
        await updater.look()

        work.updateCandidates = [game("a", "Anno")]
        await updater.look()
        await settle()
        check(!updater.isUpdating, "one at a time: Epic waits for Steam's round")

        work.updateConditions.gameOrStart = true
        await updater.look()
        check(!updater.holdsSteam && work.awake == nil && lines.last?.contains("round ends (game)") == true, "a game starts: the round ends, nothing is quit")
        check(!work.asked.contains("stopped a"), "and no hard stop")

        work.updateConditions.gameOrStart = false
        work.steam = SteamUpdateFacts(asleep: false, macOpen: false, updates: .nothing)
        time = start.addingTimeInterval(SteamUpdateRound.longest)
        await updater.look()  // the stores are asked again after six hours
        await updater.look()
        await settle()
        check(updater.isUpdating, "the gate open and Steam rested: Epic goes on")
        work.finish(.updated)
        await settle()

        // An update Steam put off to a date to come stands as nothing: the round is a look of ten minutes, then Epic and GOG are on.
        let late = FakeWork(), lateUpdater = BackgroundUpdater()
        var lateTime = start
        lateUpdater.work = late
        lateUpdater.log = { _ in }
        lateUpdater.now = { lateTime }
        late.steam = SteamUpdateFacts(asleep: false, macOpen: false, updates: .nothing)
        await lateUpdater.look()  // the stores are asked first
        await lateUpdater.look()
        late.updateCandidates = [game("z", "Zeta")]
        await lateUpdater.look()
        check(lateUpdater.holdsSteam && !lateUpdater.isUpdating, "a delayed update: the look begins, Epic waits")
        lateTime = start.addingTimeInterval(SteamUpdateRound.lookFor)
        await lateUpdater.look()
        await settle()
        check(!lateUpdater.holdsSteam && lateUpdater.isUpdating, "and after ten minutes Epic is on, hours before the date")
        late.finish(.updated)
        await settle()

        var battery = FakeWork()
        battery = FakeWork()
        let second = BackgroundUpdater()
        second.work = battery
        second.log = { _ in }
        second.now = { start }
        battery.steam = SteamUpdateFacts(asleep: true, macOpen: false, updates: .waiting)
        battery.updateConditions.onBattery = true
        await second.look()
        await second.look()
        check(!battery.asked.contains("wake steam") && !second.holdsSteam, "battery: Steam isn't woken")

        battery.updateConditions.onBattery = false
        battery.wakeAnswer = false
        await second.look()
        await second.look()
        check(battery.asked.filter { $0 == "wake steam" }.count == 1 && !second.holdsSteam, "something keeps Steam down: no round, tried again in an hour")
        await second.look()
        check(battery.asked.filter { $0 == "wake steam" }.count == 1, "not at the next look")

        let third = BackgroundUpdater(), off = FakeWork()
        third.work = off
        third.log = { _ in }
        off.updatesEnabled = false
        off.steam = SteamUpdateFacts(asleep: true, macOpen: false, updates: .waiting)
        await third.look()
        check(off.asked.isEmpty && !third.holdsSteam, "switch off: nothing")
    }

    // MARK: - Steam for Mac's turn

    typealias Mac = MacUpdateRound

    /// One look at a round, `seconds` after the start; the facts of a Steam for Mac that is up and signed in, changed by `change`.
    static func macLook(_ round: inout Mac, _ seconds: TimeInterval, last: Mac.Last? = nil, _ change: (inout MacUpdateFacts) -> Void = { _ in }) -> Mac.Step {
        var facts = MacUpdateFacts(ready: true, running: true, nobodyThere: true, signedIn: true)
        change(&facts)
        return round.look(facts, last: last, now: start.addingTimeInterval(seconds))
    }

    static func macBegun(_ change: (inout MacUpdateFacts) -> Void = { _ in }) -> Mac {
        var round = Mac()
        let step = macLook(&round, 0) { ($0.running, $0.signedIn) = (false, false); change(&$0) }
        check(step == .begin && round.holding, "it begins")
        return round
    }

    static func macRound() {
        // When it may begin.
        let off: (inout MacUpdateFacts) -> Void = { ($0.running, $0.signedIn) = (false, false) }
        let hindrances: [(String, (inout MacUpdateFacts) -> Void)] = [
            ("not set up, signed out or no room", { $0.ready = false }), ("somebody at the Mac", { $0.nobodyThere = false }),
            ("a game or a download", { $0.busy = true }), ("open by the player's hand", { $0.running = true }),
        ]
        for (name, change) in hindrances {
            var round = Mac()
            check(macLook(&round, 0, { off(&$0); $0.updates = .waiting; change(&$0) }) == .none && !round.holding, "\(name): not begun")
        }
        func may(_ end: Mac.End, _ hours: Double, waiting: Bool) -> Bool {
            Mac.mayBegin(after: .init(at: start, end: end), waiting: waiting, now: start.addingTimeInterval(hours * 3600))
        }
        check(Mac.mayBegin(after: nil, waiting: false, now: start), "never looked: it may")
        check(!may(.through, 23.9, waiting: false) && may(.through, 24, waiting: false), "nothing waits: once a day")
        check(!may(.through, 5.9, waiting: true) && may(.through, 6, waiting: true), "an update is due: six hours after the last round")
        check(!may(.waiting, 5.9, waiting: true) && may(.stuck, 6, waiting: true), "not loaded: again after six hours")
        check([.playerBack, .busy, .gone, .gate].allSatisfy { !may($0, 0.9, waiting: true) && may($0, 1, waiting: false) }, "cut off: made up for after an hour")
        check(!may(.signIn, 23.9, waiting: true) && may(.signIn, 24, waiting: true), "it asks for a sign-in: a day, whatever waits")
        check(may(.through, -1, waiting: false), "the clock was set back: it may")

        // Valheim, 13.12.2026: up at 00:19:08, signed in 5 s later, the update's date long over by now: it loads at once.
        var valheim = macBegun { ($0.updates, $0.names) = (.waiting, ["Valheim"]) }
        check(macLook(&valheim, 2, { $0.signedIn = false; $0.updates = .waiting }) == .hold, "coming up")
        check(macLook(&valheim, 15, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(14) }) == .hold, "loads")
        check(macLook(&valheim, 60, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(14); $0.nobodyThere = false }) == .hold,
              "the player comes back: it loads on")
        check(macLook(&valheim, 90, { $0.nobodyThere = false }) == .hold, "done, another may follow")
        check(macLook(&valheim, 121, { $0.nobodyThere = false }) == .over(.through) && !valheim.holding, "nothing followed: over")

        // The same day as it was: the update found and put off by four hours – to Nightforge nothing to wait for (`standing`).
        var putOff = macBegun()
        check(macLook(&putOff, 5) == .hold && macLook(&putOff, 5 + Mac.lookFor - 1) == .hold, "it gets three minutes from its sign-in on")
        check(macLook(&putOff, 5 + Mac.lookFor) == .over(.through), "then it's quit")

        // Nobody back, an update due and not loaded.
        var idle = macBegun()
        _ = macLook(&idle, 5) { $0.updates = .waiting }
        check(macLook(&idle, 5 + Mac.lookFor, { $0.updates = .waiting }) == .over(.waiting), "due, and it doesn't load: over, it still waits")
        // The player is back before anything loads.
        var back = macBegun()
        _ = macLook(&back, 5)
        check(macLook(&back, 30, { $0.nobodyThere = false }) == .hold, "a due one begins within seconds: a minute is left to it")
        check(macLook(&back, 65, { $0.nobodyThere = false }) == .over(.playerBack), "then it makes room")
        var backWaiting = macBegun()
        _ = macLook(&backWaiting, 5)
        check(macLook(&backWaiting, 65, { $0.nobodyThere = false; $0.updates = .waiting }) == .over(.playerBack), "also with one waiting: made up for in an hour")

        // Two games one after the other; the pause between them.
        var two = macBegun()
        _ = macLook(&two, 5) { $0.updates = .loading }
        check(macLook(&two, 1000, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(980) }) == .hold
              && macLook(&two, 1000 + Mac.lookFor - 1, { $0.updates = .waiting }) == .hold
              && macLook(&two, 1200, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(1190) }) == .hold, "the next one loads: held")
        // Loading without a line in its log.
        check(macLook(&two, 1190 + Mac.stall - 1, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(1190) }) == .hold
              && macLook(&two, 1190 + Mac.stall, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(1190) }) == .over(.stuck), "stuck for twenty minutes: over")
        var old = macBegun()
        check(macLook(&old, 5, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(-9 * 86400) }) == .hold,
              "a log nine days old at the start isn't a stall")
        var long = macBegun()
        _ = macLook(&long, 5) { $0.updates = .loading }
        check(macLook(&long, Mac.longest, { $0.updates = .loading; $0.lastSign = start.addingTimeInterval(Mac.longest) }) == .over(.tooLong), "six hours at most")

        // Its sign-in.
        var asks = macBegun()
        check(macLook(&asks, 10, { $0.signedIn = false; $0.asksForSignIn = true }) == .over(.signIn), "it asks for a sign-in: over at once")
        var never = macBegun()
        check(macLook(&never, Mac.signInFor - 1, { $0.signedIn = false }) == .hold
              && macLook(&never, Mac.signInFor, { $0.signedIn = false }) == .over(.signIn), "it never signs in: three minutes")
        var itself = macBegun()
        check(macLook(&itself, 170, { $0.signedIn = false; $0.updatingItself = true }) == .hold
              && macLook(&itself, 200, { ($0.running, $0.signedIn, $0.updatingItself) = (false, false, true) }) == .hold
              && macLook(&itself, 200 + Mac.signInFor - 1, { $0.signedIn = false }) == .hold, "it updates itself and starts again: the time counts from there")
        check(macLook(&itself, 390) == .hold && macLook(&itself, 390 + Mac.lookFor) == .over(.through), "and it gets its look")

        // It goes away, or something needs a Steam.
        var gone = macBegun()
        check(macLook(&gone, 30, off) == .hold && macLook(&gone, 60, off) == .over(.gone), "it never came up: over after a minute")
        var quit = macBegun()
        _ = macLook(&quit, 5)
        check(macLook(&quit, 20, off) == .over(.gone), "quit while it looked: over")
        var signedOut = macBegun()
        _ = macLook(&signedOut, 5)
        check(macLook(&signedOut, 20, { $0.signedIn = false }) == .over(.gone), "signed out by the other Steam: over")
        var game = macBegun()
        _ = macLook(&game, 5) { $0.updates = .loading }
        check(macLook(&game, 20, { $0.updates = .loading; $0.busy = true }) == .over(.busy), "a game: over, though it loads")

        check(Mac.makesRoom(windowsDownload: true, nobodyThere: false), "the player downloads a Windows game: the update makes room")
        check(!Mac.makesRoom(windowsDownload: true, nobodyThere: true), "a paused one with nobody there keeps nothing back")
        check(!Mac.makesRoom(windowsDownload: false, nobodyThere: false), "no download, no reason")

        // A second round knows nothing of the first.
        check(macLook(&game, 7200, last: .init(at: start, end: .busy), off) == .begin
              && macLook(&game, 7200 + 5, { $0.updates = .nothing }) == .hold && macLook(&game, 7200 + 5 + Mac.lookFor - 1) == .hold, "a new round, a full look")

        // Kept across Nightforge's starts.
        let defaults = TestDefaults.suite("macupdates")
        check(Mac.Last(defaults: defaults) == nil, "nothing kept yet")
        Mac.Last(at: start, end: .waiting).keep(in: defaults)
        check(Mac.Last(defaults: defaults) == Mac.Last(at: start, end: .waiting), "kept and read back")
        defaults.set(["at": start, "end": "whatever"], forKey: Mac.Last.key)
        check(Mac.Last(defaults: defaults) == nil, "an end it doesn't know: as if never looked")
    }

    @MainActor static func macRunner() async {
        let work = FakeWork(), updater = BackgroundUpdater()
        var lines: [String] = [], time = start
        updater.work = work
        updater.log = { lines.append($0) }
        updater.now = { time }
        work.nobodyAtTheMac = false
        work.mac = MacUpdateFacts(ready: true, nobodyThere: true, updates: .waiting, names: ["Valheim"])
        await updater.look()  // the stores are asked first
        await updater.look()
        check(work.asked == ["check"] && work.macLooks == 0, "somebody at the Mac: not even looked at")
        work.nobodyAtTheMac = true
        await updater.look()
        check(work.asked == ["check", "begin mac"] && lines.last == "Updates: Steam for Mac starts out of sight, nobody is at the Mac; waiting: Valheim", "nobody there: begun, \(lines)")

        work.steam = SteamUpdateFacts(asleep: true, macOpen: false, updates: .waiting)
        work.updateCandidates = [game("a", "Anno")]
        work.mac = MacUpdateFacts(ready: true, running: true, nobodyThere: true, signedIn: true, updates: .loading, names: ["Valheim"])
        time += 15
        await updater.look()
        await settle()
        check(work.awake == "Valheim" && !work.asked.contains("wake steam") && !updater.isUpdating, "it loads: the Mac stays awake, the others wait")
        work.nobodyAtTheMac = false
        work.mac?.nobodyThere = false
        work.updateConditions.playerBusy = true
        time += 15
        await updater.look()
        check(work.awake == "Valheim" && !work.asked.contains("end mac"), "the player is back and opens Settings: it loads on")
        work.updateConditions.playerBusy = false
        work.mac = MacUpdateFacts(ready: true, running: true, signedIn: true)
        time += 15
        await updater.look()
        check(work.awake == nil && !work.asked.contains("end mac"), "through: the Mac may sleep, another game may follow")
        time += Mac.gap
        await updater.look()
        await settle()
        check(work.asked.contains("end mac") && work.lastMacUpdates == .init(at: time, end: .through) && lines.contains { $0.hasSuffix("round is over: nothing is left to load") },
              "nothing followed: back to the Windows Steam, written down")
        check(updater.isUpdating, "and Epic's turn in the same look")
        work.finish(.updated)
        await settle()

        // The gate closes.
        let play = FakeWork(), second = BackgroundUpdater()
        second.work = play
        second.log = { _ in }
        var secondTime = start
        second.now = { secondTime }
        play.mac = MacUpdateFacts(ready: true, nobodyThere: true)
        await second.look()
        await second.look()
        play.mac = MacUpdateFacts(ready: true, running: true, nobodyThere: true, signedIn: true, updates: .loading)
        await second.look()
        check(play.awake == "Steam", "no name known: Steam's")
        play.updateConditions.gameOrStart = true
        await second.look()
        check(play.asked == ["check", "begin mac", "end mac"] && play.lastMacUpdates?.end == .gate && play.awake == nil, "a game starts: over at once")
        play.updateConditions.gameOrStart = false
        play.mac = MacUpdateFacts(ready: true, nobodyThere: true, updates: .waiting)
        secondTime = start.addingTimeInterval(Mac.cutRetry - 1)
        let looks = play.macLooks
        await second.look()
        check(play.macLooks == looks, "not looked at again before the hour is over")
        secondTime = start.addingTimeInterval(Mac.cutRetry)
        await second.look()
        check(play.asked.filter { $0 == "begin mac" }.count == 2, "then made up for")
        play.updatesEnabled = false
        await second.look()
        check(play.asked.last == "end mac", "the switch goes off: over")

        // Something in the way of the start; and Windows' round before it.
        let blocked = FakeWork(), third = BackgroundUpdater()
        third.work = blocked
        third.log = { _ in }
        third.now = { start }
        blocked.mac = MacUpdateFacts(ready: true, nobodyThere: true)
        blocked.beginAnswer = false
        await third.look()
        await third.look()
        await third.look()
        check(blocked.asked == ["check", "begin mac"] && blocked.lastMacUpdates?.end == .busy, "in the way: not begun, nothing to end, an hour's pause")
        let both = FakeWork(), fourth = BackgroundUpdater()
        fourth.work = both
        fourth.log = { _ in }
        fourth.now = { start }
        both.steam = SteamUpdateFacts(asleep: false, macOpen: false, updates: .nothing)
        both.mac = MacUpdateFacts(ready: true, nobodyThere: true, updates: .waiting)
        await fourth.look()
        await fourth.look()
        await fourth.look()
        check(fourth.holdsSteam && !both.asked.contains("begin mac"), "the Windows Steam looks first")
    }

    static func openNames() throws {
        let lib = FileManager.default.temporaryDirectory.appendingPathComponent("macopen-\(UUID().uuidString)/steamapps")
        defer { try? FileManager.default.removeItem(at: lib.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: lib, withIntermediateDirectories: true)
        func put(_ id: Int, _ name: String, _ text: String) throws {
            try text.replacingOccurrences(of: "\t\"appid\"", with: "\t\"name\"\t\t\"\(name)\"\n\t\"appid\"")
                .write(to: lib.appendingPathComponent("appmanifest_\(id).acf"), atomically: true, encoding: .utf8)
        }
        let over = "\(Int(start.timeIntervalSince1970) - 9 * 86400)", later = "\(Int(start.timeIntervalSince1970) + 14874)"
        try put(1, "Dying Light", manifest(1, behavior: "0"))
        try put(2, "Tomb Raider", manifest(2, behavior: "0", flags: 6, target: 200, scheduled: later))
        check(SteamAutoUpdate.open(in: [lib], now: start) == (.nothing, []), "none, and one put off to a date to come: nothing to start Steam for")
        try put(892970, "Valheim", manifest(892970, behavior: "0", flags: 6, scheduled: over))
        check(SteamAutoUpdate.open(in: [lib], now: start) == (.waiting, ["Valheim"]), "Valheim as it stood on 22.12.: its date is over, it's due")
        try put(4, "Asphalt", manifest(4, behavior: "0", flags: 6 | 1024))
        check(SteamAutoUpdate.open(in: [lib], now: start) == (.loading, ["Asphalt", "Valheim"]), "one loads: it comes first")
    }

    static func main() async {
        planner()
        await runner()
        do {
            try manifests()
            try dates()
            try openNames()
        } catch {
            check(false, "the test's own files: \(error)")
        }
        steamRound()
        await steamRunner()
        macRound()
        await macRunner()
        print(failures == 0 ? "✓ BackgroundUpdatesTest" : "\(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}

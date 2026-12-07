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

    func runUpdate(_ id: GameID) async -> StoreUpdate {
        asked.append("update \(id.id)")
        outcome = nil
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

        for (outcome, wait) in [(StoreUpdate.updated, 6 * 3600.0), (.failed("disk"), 6 * 3600), (.skipped(.busy), 300),
                                (.skipped(.offline), 1800)] {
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
        check(work.asked.last == "update a" && work.awake == "Anno" && updater.note != nil, "then one game, the Mac awake")
        await updater.look()
        await settle()
        check(work.asked.filter { $0.hasPrefix("update") }.count == 1, "one at a time")

        work.finish(.updated)
        await settle()
        check(updater.updated == ["Anno"] && work.asked.last == "finished a" && work.awake == nil, "done: counted, the Mac may sleep")

        await updater.look()
        await settle()
        check(work.asked.last == "update b", "then the next")
        work.updateConditions.gameOrStart = true
        await updater.look()
        check(Array(work.asked.suffix(2)) == ["cancelled b", "stopped b"], "a game starts: called off, and waited for")
        check(!updater.isUpdating && updater.updated.isEmpty && work.awake == nil, "nothing under way, the line is gone")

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
        check(updater.updated.isEmpty && !updater.isUpdating, "nothing fetched isn't counted")
        let before = work.asked.count
        await updater.look()
        await settle()
        check(work.asked.count == before, "and not tried again at once")
    }

    static func main() async {
        planner()
        await runner()
        print(failures == 0 ? "✓ BackgroundUpdatesTest" : "\(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}

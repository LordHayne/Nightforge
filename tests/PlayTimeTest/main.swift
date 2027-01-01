// The time a game was really played (PlayTime): the Mac's sleep, the overlay's pauses, both, a clock set anew, a Nightforge
// and a Mac started anew. On made-up times, but for the last look at this Mac's own: tests/PlayTimeTest/run.sh
import Foundation

@main
struct PlayTimeTest {
    nonisolated(unsafe) static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Pause = PlayTime.Pause

    /// A Mac on an evening: what its clock on the wall says and how long it has been awake.
    struct Evening {
        var wall: TimeInterval = 1_798_600_000
        var awake: TimeInterval = 50_000
        var pauses: [Pause] = []

        mutating func plays(_ seconds: TimeInterval) { wall += seconds; awake += seconds }
        mutating func sleeps(_ seconds: TimeInterval) { wall += seconds }
        mutating func setsClock(by seconds: TimeInterval) { wall += seconds }
        mutating func pauses(_ seconds: TimeInterval, asleep: TimeInterval = 0) {
            pauses = PlayTime.pausing(pauses, at: awake)
            plays(seconds)
            sleeps(asleep)
            pauses = PlayTime.resuming(pauses, at: awake)
        }
    }

    /// Minutes counted for an evening: Epic, GOG and Battle.net are all given this one number (LibraryModel.watchForGameEnd).
    static func minutes(_ evening: (inout Evening) -> Void) -> (counted: Int, onTheWall: Int) {
        var now = Evening()
        let start = now
        evening(&now)
        return (PlayTime.minutes(from: start.awake, to: now.awake, pauses: now.pauses), Int((now.wall - start.wall) / 60))
    }

    static func main() {
        let hour: TimeInterval = 3600
        check(minutes { $0.plays(90 * 60) }.counted == 90, "an hour and a half without a break: all of it, as before")
        check(minutes { $0.plays(59) }.counted == 0, "under a minute: none")

        let night = minutes { $0.plays(hour); $0.sleeps(8 * hour); $0.plays(hour / 2) }
        check(night.counted == 90 && night.onTheWall == 570, "a night with the lid shut: \(night.counted) minutes, the clock on the wall says \(night.onTheWall)")
        check(minutes { $0.plays(hour); $0.pauses(20 * 60); $0.plays(hour) }.counted == 120, "twenty minutes under the overlay aren't played")
        check(minutes { $0.plays(hour); $0.pauses(60); $0.plays(600); $0.pauses(120); $0.plays(600) }.counted == 80, "two pauses, both off")
        let both = minutes { $0.plays(hour); $0.pauses(10 * 60, asleep: 8 * hour); $0.plays(hour) }
        check(both.counted == 120, "paused, asleep in the pause, played on: the sleep is taken off once, not twice (\(both.counted))")
        check(minutes { $0.plays(hour); $0.sleeps(8 * hour); $0.pauses(600); $0.plays(hour) }.counted == 120, "asleep first, then a pause")
        check(minutes { $0.plays(hour); $0.setsClock(by: -2 * hour); $0.plays(hour) }.counted == 120, "the clock put back two hours: nothing lost")
        check(minutes { $0.plays(hour); $0.setsClock(by: 24 * hour); $0.plays(hour) }.counted == 120, "a day ahead: nothing won")

        // Ended under the overlay: the pause has no end yet when the game's end is counted.
        check(PlayTime.played(from: 1000, to: 5000, pauses: [Pause(from: 4000)]) == 3000, "quit out of the pause: counted up to it")
        // Another game's pause before this one began, and one that reaches into it.
        check(PlayTime.played(from: 1000, to: 2000, pauses: [Pause(from: 100, to: 400)]) == 1000, "a pause from before the session isn't this one's")
        check(PlayTime.played(from: 1000, to: 2000, pauses: [Pause(from: 900, to: 1100)]) == 900, "of one that began before it only the rest")
        check(PlayTime.played(from: 1000, to: 2000, pauses: [Pause(from: 2500, to: 2600)]) == 1000, "nor is a later one")

        // Nightforge started anew: it knows no pause from before, lets a held game run on and counts from where it follows it.
        check(PlayTime.resuming([], at: 700) == [], "a game held by the Nightforge before runs on: there is no pause to end")
        check(PlayTime.played(from: 9000, to: 9000 + hour, pauses: PlayTime.resuming([], at: 8999)) == hour, "from then on it counts like any other")
        // The Mac started anew: its time awake begins again, marks from before say nothing.
        check(PlayTime.played(from: 780_000, to: 300, pauses: [Pause(from: 780_100, to: 780_200)]) == 0, "marks from before the Mac's start: none, never less")

        // Stopped twice (another look while it's held), run on twice (the overlay closes, then Nightforge quits).
        check(PlayTime.pausing([Pause(from: 10)], at: 20) == [Pause(from: 10)], "held already: the pause goes on")
        check(PlayTime.resuming([Pause(from: 10, to: 15)], at: 20) == [Pause(from: 10, to: 15)], "ended already: it stays as it was")
        check(PlayTime.pausing([Pause(from: 10, to: 15)], at: 20) == [Pause(from: 10, to: 15), Pause(from: 20)], "the next one beside it")

        // This Mac's own time awake: it goes with the clock, and is behind it by the time slept since the start.
        let before = PlayTime.now
        Thread.sleep(forTimeInterval: 0.2)
        let went = PlayTime.now - before
        check(went >= 0.19 && went < 5, "the Mac's time awake goes on: \(went)")

        print(failures == 0 ? "✓ PlayTime: neither the Mac's sleep nor a pause under the overlay counts as played" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

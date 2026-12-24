// Checks when a screen outside counts as showing its picture, and what is learned of each (SteadyPlan):
// tests/ScreenSteadyTest/run.sh
import Foundation

@main
struct ScreenSteadyTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        typealias Plan = SteadyPlan
        var times = Plan.Times()

        // A screen nobody knows yet.
        check(Plan.quiet(times, tv: true, came: false) == 8 && Plan.quiet(times, tv: false, came: false) == 3, "another signal, without a lesson: eight seconds for a TV, three for a monitor")
        check(Plan.quiet(times, tv: true, came: true) > 10, "a TV just connected: past the ten seconds after which HDR came")
        check(Plan.returns(times) == 30, "without a lesson a screen that went is awaited for half a minute")

        // Nothing happened since Nightforge began: no wait at all.
        var course = Plan.Course()
        check(!course.holds(at: 100, asked: 100, times: times, tv: true), "a TV that was there all along: at once")

        // A change, and quiet after it.
        course.change(at: 100, times: &times)
        check(course.holds(at: 107, asked: 100, times: times, tv: true), "seven seconds after a new signal: dark")
        check(!course.holds(at: 108.1, asked: 100, times: times, tv: true), "eight seconds without another change: the light")
        var fresh = Plan.Course(), none = Plan.Times()
        fresh.change(at: 100, new: true, times: &none)
        check(fresh.holds(at: 110, asked: 100, times: none, tv: true) && !fresh.holds(at: 111.1, asked: 100, times: none, tv: true), "a TV that came: eleven")
        check(!course.holds(at: 103.1, asked: 100, times: times, tv: false), "a monitor is quicker")
        check(times == Plan.Times(away: [], pauses: [0]), "nothing followed: nothing to learn")

        // The evening of 24.12.2026: the DENON-AVR gone at 16:08:37, back at 16:09:20, HDR ten seconds after its picture.
        times = Plan.Times()
        course = Plan.Course()
        course.change(at: 1000, times: &times)
        course.go(at: 1002, times: &times)
        check(course.holds(at: 1020, asked: 1000, times: times, tv: true), "gone while the opening waits: it waits on")
        check(!course.holds(at: 1033, asked: 1000, times: times, tv: true), "… for half a minute the first time")
        check(!course.holds(at: 1005, asked: 1004, times: times, tv: true), "gone before somebody switched console mode on: not awaited")
        course.change(at: 1045, times: &times)
        check(times.away == [43], "43 seconds away, kept")
        check(times.pauses == [2], "the time away is no pause between two changes")
        check(Plan.returns(times) == 53, "the next time it may take that long, and ten more")
        check(course.holds(at: 1060, asked: 1000, times: times, tv: true) && !course.holds(at: 1060.5, asked: 1000, times: times, tv: true),
              "back: eleven seconds and a tenth of the time away")
        course.change(at: 1055, times: &times)
        check(times.pauses == [10], "HDR came ten seconds later: the longest pause in one go")
        check(course.holds(at: 1060, asked: 1000, times: times, tv: true), "every change starts the quiet anew")
        check(abs(Plan.quiet(times, tv: true, came: false) - 12.3) < 0.01, "from now on it waits past such a second change")

        // Another evening: the change alone is not enough any more.
        course = Plan.Course()
        course.change(at: 5000, times: &times)
        check(times.pauses == [10, 0], "a new go")
        check(course.holds(at: 5011, asked: 5000, times: times, tv: true) && !course.holds(at: 5012.5, asked: 5000, times: times, tv: true),
              "twelve seconds and a bit, as learned")

        // Nightforge's own change with the same signal: the TV can't have gone dark.
        let before = times
        var own = Plan.Course()
        own.change(at: 7000, times: &times)
        own.same(since: 6999.9, times: &times)
        check(!own.holds(at: 7000.5, asked: 6999, times: times, tv: true), "the same signal: at once")
        check(times == before, "… and nothing of it is kept, or five starts would wipe out what was learned")
        own.change(at: 7100, times: &times)
        own.same(since: 7200, times: &times)
        check(own.holds(at: 7101, asked: 7100, times: times, tv: true), "a change before Nightforge's own still counts")
        own.seen()
        check(!own.holds(at: 7101, asked: 7100, times: times, tv: true), "the player says they see it: at once")

        // Switched off for the night is no lesson.
        times = Plan.Times()
        var night = Plan.Course()
        night.go(at: 10, times: &times)
        night.change(at: 4000, times: &times)
        check(times.away.isEmpty, "off for an hour: nothing about the TV")

        // Bounds, and an old receiver is forgotten.
        times = Plan.Times(away: [119], pauses: [20])
        check(Plan.quiet(times, tv: true, came: true) == Plan.longest && Plan.returns(times) == 60, "never longer than twenty seconds, never awaited over a minute")
        for _ in 0..<Plan.kept {
            times.wasAway(1)
            times.began()
        }
        check(times.away.count == Plan.kept && times.pauses.count == Plan.kept, "five of each are kept")
        check(Plan.quiet(times, tv: true, came: false) < 8.5, "a new, quicker receiver: the old one's times are gone")

        // The opening's own limit leaves room for all of it.
        check(ConsoleOpeningPlan.waits(for: Plan.returns(Plan.Times(away: [50])) + Plan.longest - 1, ready: false, tvBusy: true),
              "a minute away and the longest quiet: the opening still waits")

        // Kept for each screen.
        let defaults = TestDefaults.suite("ScreenSteadyTest")
        check(TVSettings.times("a", in: defaults) == Plan.Times(), "nothing known: empty")
        TVSettings.setTimes(Plan.Times(away: [43], pauses: [0, 10]), for: "a", in: defaults)
        TVSettings.setSoundOnTV(true, for: "a", in: defaults)
        check(TVSettings.times("a", in: defaults) == Plan.Times(away: [43], pauses: [0, 10]) && TVSettings.soundOnTV("a", in: defaults) == true,
              "the times stand beside the screen's other settings")
        check(TVSettings.times("b", in: defaults) == Plan.Times(), "another screen learns for itself")

        guard failures == 0 else {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ when a TV or monitor shows its picture")
    }
}

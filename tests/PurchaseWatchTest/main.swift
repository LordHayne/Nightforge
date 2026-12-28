// Checks when Nightforge looks for a game just bought, and that the window's model does it: tests/PurchaseWatchTest/run.sh
import Foundation

@main
struct PurchaseWatchTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// The seconds after the return at which a store is asked, looking as the watch does.
    static func asks(lastAsked: TimeInterval, fromBrowser: Bool, for seconds: TimeInterval) -> [TimeInterval] {
        let returned = Date(timeIntervalSinceReferenceDate: 1_000_000)
        var last = returned.addingTimeInterval(lastAsked), at: TimeInterval = 0, out: [TimeInterval] = []
        while at <= seconds {
            let now = returned.addingTimeInterval(at)
            if PurchaseWatch.askDue(lastAsked: last, returned: returned, fromBrowser: fromBrowser, now: now) {
                out.append(at)
                last = now
            }
            at += PurchaseWatch.pause(sinceReturn: at)
        }
        return out
    }

    static func main() {
        // MARK: Epic and GOG
        check(asks(lastAsked: -60, fromBrowser: true, for: 120) == [0, 16, 46],
              "back from the browser: at once, then twice more: \(asks(lastAsked: -60, fromBrowser: true, for: 120))")
        check(asks(lastAsked: -3, fromBrowser: true, for: 120).first == 8, "asked 3 s ago: not again before 10 s are up")
        check(asks(lastAsked: -60, fromBrowser: false, for: 200).isEmpty, "back from another app: not each time")
        check(asks(lastAsked: -60, fromBrowser: false, for: 700) == [240, 540], "but every five minutes while it's in front: \(asks(lastAsked: -60, fromBrowser: false, for: 700))")
        check(asks(lastAsked: -100_000, fromBrowser: false, for: 10) == [0], "not asked for long: at once")

        // MARK: When it looks
        check(PurchaseWatch.pause(sinceReturn: 0) == 2 && PurchaseWatch.pause(sinceReturn: 179) == 2, "quick for three minutes")
        check(PurchaseWatch.pause(sinceReturn: 180) == 10, "then at ease")
        check(PurchaseWatch.looks(gameUnderWay: false, nobodyThere: false), "the player is there")
        check(!PurchaseWatch.looks(gameUnderWay: true, nobodyThere: false), "a game has the Mac to itself")
        check(!PurchaseWatch.looks(gameUnderWay: false, nobodyThere: true), "nobody there buys nothing")

        print(failures == 0 ? "✓ PurchaseWatchTest" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }
}

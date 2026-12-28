// Checks a start by macOS at login (LoginStart): how it's told apart from one by hand, what it does, and the watch
// over the front, against stand-ins for macOS. Nothing is sent, registered or brought to the front:
// tests/LoginStartTest/run.sh
import AppKit

@main
@MainActor
struct LoginStartTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// An Apple event as one app sends it to another: `data` as `keyAEPropData`, nil for none. Only built, never sent.
    static func event(_ id: AEEventID, data: NSAppleEventDescriptor? = nil) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: id, targetDescriptor: nil,
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        if let data { event.setParam(data, forKeyword: AEKeyword(keyAEPropData)) }
        return event
    }

    static func main() async {
        telling()
        rule()
        await watching()
        firstThing()
        print(failures == 0 ? "✓ LoginStart" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// Anmeldeobjekt or not.
    static func telling() {
        let atLogin = OSType(keyAELaunchedAsLogInItem)
        // As loginwindow builds it: a type ('type') holding 'lgit' (docs/ENTWURF-KONSOLENSTART.md).
        check(LoginStart.asLoginItem(event(AEEventID(kAEOpenApplication), data: NSAppleEventDescriptor(typeCode: atLogin))),
              "loginwindow's open-application event: a start at login")
        check(LoginStart.asLoginItem(event(AEEventID(kAEOpenApplication), data: NSAppleEventDescriptor(enumCode: atLogin))),
              "the same value as an enumeration: a start at login")
        check(!LoginStart.asLoginItem(event(AEEventID(kAEOpenApplication))), "the Finder, the Dock, `open`: the event bare, a start by hand")
        check(!LoginStart.asLoginItem(event(AEEventID(kAEOpenApplication), data: NSAppleEventDescriptor(typeCode: OSType(keyAELaunchedAsServiceItem)))),
              "opened as a service item: not a start at login")
        check(!LoginStart.asLoginItem(event(AEEventID(kAEReopenApplication), data: NSAppleEventDescriptor(typeCode: atLogin))),
              "another event, whatever it carries: not a start at login")
        check(!LoginStart.asLoginItem(nil), "no event, as after a start from Terminal: a start by hand")
    }

    /// Anmeldeobjekt yes or no, console mode last on or off, controller there or not.
    static func rule() {
        TestDefaults.useWorkFolder()
        let defaults = TestDefaults.suite("loginStart")
        for atLogin in [true, false] {
            for modeOn in [true, false] {
                defaults.set(modeOn, forKey: ConsoleMode.onKey)
                for pad in [true, false] {
                    let name = "login item \(atLogin), console mode last \(modeOn ? "on" : "off"), controller \(pad)"
                    let plan = LoginStart.plan(asLoginItem: atLogin, consoleModeOn: ConsoleMode.isOn(defaults))
                    check(plan == (atLogin && modeOn ? .consoleInFront : .asUsual),
                          "\(name): to the front only at login with console mode on")
                    // Full screen is every start's, login or not: it follows console mode alone.
                    check(ConsoleMode.wantsFullScreen(consoleMode: ConsoleMode.isOn(defaults), fullScreen: false) == modeOn,
                          "\(name): full screen exactly with console mode on")
                    // The controller only matters to the request, which comes with the mode off, login or not.
                    check(ConsoleMode.offers(asked: false, on: ConsoleMode.isOn(defaults), padConnected: pad, inFront: true,
                                             firstStart: false, gameOn: false, somethingOpen: false) == (!modeOn && pad),
                          "\(name): the request only with a controller and the mode off")
                    let line = LoginStart.line(asLoginItem: atLogin, plan: plan)
                    check((line != nil) == atLogin, "\(name): wine.log has a line for a start at login only")
                    check(line.map { $0.contains(modeOn ? "console mode on" : "console mode off") } ?? true,
                          "\(name): the line says which")
                }
            }
        }
        defaults.removeObject(forKey: ConsoleMode.onKey)
        check(LoginStart.plan(asLoginItem: true, consoleModeOn: ConsoleMode.isOn(defaults)) == .asUsual,
              "never switched on: a start as any other")
    }

    /// A Mac for the watch: `looks` counts the sleeps, one before each look and one at the end.
    final class FakeMac {
        var slept: [TimeInterval] = []
        var asked = 0
        var notes: [String] = []
        var front = false
        var game = false
        var moved = false
        /// What happens on the Mac before the look after sleep number `n` (from 1).
        var before: (Int, FakeMac) -> Void = { _, _ in }
        /// Whether asking for the front works.
        var grants = false

        var mac: LoginStart.Mac {
            LoginStart.Mac(sleep: { self.slept.append($0); self.before(self.slept.count, self) },
                           frontmost: { self.front }, gameOn: { self.game }, playerMoved: { self.moved },
                           comeToFront: { self.asked += 1; if self.grants { self.front = true } },
                           note: { self.notes.append($0) })
        }
    }

    static func watching() async {
        let looks = LoginStart.looks
        check(looks == looks.sorted() && looks.first.map { $0 > 0 } == true, "the looks come one after the other")
        check((looks.last ?? 0) <= 30, "the watch ends within half a minute: afterwards the front is nobody's business")

        let behind = FakeMac()
        await LoginStart.seeToTheFront(behind.mac)
        check(behind.slept == [1, 2, 5, 7, 1], "looks at 1, 3, 8 and 15 s, and a moment for the last request: \(behind.slept)")
        check(behind.asked == looks.count, "never in front: asked at every look")
        check(behind.notes.last == "Login start: Nightforge isn't in front", "and the log says it didn't get there")

        let there = FakeMac()
        there.front = true
        await LoginStart.seeToTheFront(there.mac)
        check(there.asked == 0, "in front already: nothing asked")
        check(there.notes == ["Login start: Nightforge is in front"], "one line at the end")

        let once = FakeMac()
        once.grants = true
        await LoginStart.seeToTheFront(once.mac)
        check(once.asked == 1 && once.notes.last == "Login start: Nightforge is in front", "granted at once: asked once")

        // Another login item opening later takes the front.
        let taken = FakeMac()
        taken.grants = true
        taken.before = { number, mac in if number == 3 { mac.front = false } }
        await LoginStart.seeToTheFront(taken.mac)
        check(taken.asked == 2 && taken.front, "pushed behind later: asked again")

        let game = FakeMac()
        game.before = { number, mac in if number == 2 { mac.game = true } }
        await LoginStart.seeToTheFront(game.mac)
        check(game.asked == 1 && game.slept.count == 2, "a game starts: the front is its, the watch ends")
        check(game.notes.last == "Login start: a game is on, the front is its", "and says so")

        let player = FakeMac()
        player.moved = true
        await LoginStart.seeToTheFront(player.mac)
        check(player.asked == 0 && player.slept == [1], "the player clicked or pressed ⌘: nothing asked, the watch ends")
        check(player.notes == ["Login start: the player has moved, the front stays as it is"], "and says so")
    }

    /// The launch's event is gone once the run loop moves on: asked first in applicationDidFinishLaunching.
    static func firstThing() {
        let app = (try? String(contentsOfFile: "Sources/Nightforge/App.swift", encoding: .utf8)) ?? ""
        let launch = app.components(separatedBy: "func applicationDidFinishLaunching(_ notification: Notification) {").dropFirst().first ?? ""
        let first = launch.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("//") }
        check(first == "let atLogin = LoginStart.asLoginItem(NSAppleEventManager.shared().currentAppleEvent)",
              "the app reads the launch's event first thing")
        check(launch.contains("startedByMacOS(atLogin: atLogin)"), "and acts on it")
    }
}

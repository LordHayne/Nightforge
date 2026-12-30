// Checks where GameAudio sends the sound in console mode on a TV and when it goes back, with made-up
// device lists – the Mac's own audio settings are never touched: tests/ConsoleSoundTest/run.sh
import Foundation

@main
struct ConsoleSoundTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Device = GameAudio.Device

    static func main() {
        let speakers = Device(uid: "spk", name: "Speakers", transport: .builtIn, speakers: true)
        let phones = Device(uid: "bt", name: "Headphones", transport: .bluetooth)
        let tvOut = Device(uid: "hdmi", name: "AV receiver", transport: .hdmi)
        let other = Device(uid: "dp", name: "Monitor", transport: .displayPort)
        let all = [speakers, phones, tvOut]
        let tv = "AV receiver"
        func decide(_ moment: GameAudio.Moment, _ devices: [Device] = all, tv: String? = tv, current: String?,
                    _ state: GameAudio.Switched = .none, wants: Bool? = nil, console: Bool = true) -> (GameAudio.Action, GameAudio.Switched) {
            GameAudio.decide(moment, tv: tv, devices: devices, current: current, switched: state, wantsTV: wants, console: console)
        }

        // Entering: from headphones to the TV's output, the old one remembered.
        var (action, state) = decide(.consoleOn, current: "bt")
        check(action == .switchTo(tvOut) && state == .moved(from: "bt", to: "hdmi"), "console on, headphones: to the TV, headphones kept")
        (action, state) = decide(.consoleOn, current: "spk")
        check(action == .switchTo(tvOut) && state == .moved(from: "spk", to: "hdmi"), "console on, speakers: to the TV")
        (action, state) = decide(.consoleOn, current: "hdmi")
        check(action == .none && state == .none, "already on the TV: nothing, nothing kept")
        (action, _) = decide(.consoleOn, tv: nil, current: "bt")
        check(action == .none, "no TV shows Nightforge: nothing changes")
        (action, _) = decide(.consoleOn, [speakers, phones], current: "bt")
        check(action == .none, "the TV has no output: nothing changes")
        (action, _) = decide(.consoleOn, [speakers, phones, tvOut, other], tv: "", current: "bt")
        check(action == .none, "two screens' outputs and no name to tell: no guess")
        (action, _) = decide(.consoleOn, [speakers, phones, tvOut, other], tv: "Monitor", current: "bt")
        check(action == .switchTo(other), "of two outputs, the one named like the screen")
        (action, _) = decide(.consoleOn, current: "bt", wants: false)
        check(action == .switchTo(tvOut), "console mode goes before the player's earlier wish for this TV's speakers")
        (action, _) = decide(.consoleOn, current: nil)
        check(action == .none, "no default output known: nothing")
        (action, _) = decide(.consoleOn, current: "bt", console: false)
        check(action == .none, "switch off: headphones stay, as before")

        // Without console mode the old rule: only away from the speakers.
        (action, _) = decide(.plugged, current: "bt", console: false)
        check(action == .none, "no console mode: a TV plugged in leaves headphones alone")
        (action, _) = decide(.plugged, current: "bt")
        check(action == .switchTo(tvOut), "console mode on, a TV plugged in: its sound from headphones too")

        // The player picks another output during the mode: it stays, also at a game's start and when leaving.
        let moved = GameAudio.Switched.moved(from: "spk", to: "hdmi")
        (action, state) = decide(.chosen, current: "bt", moved)
        check(action == .none && state == .declined, "headphones picked during the mode: declined")
        (action, state) = decide(.gameStarts, current: "bt", .declined)
        check(action == .none && state == .declined, "a game starting leaves the pick")
        (action, state) = decide(.consoleOff, current: "bt", .declined)
        check(action == .none, "leaving the mode doesn't overwrite the pick")
        (action, state) = decide(.consoleOff, current: "bt", moved)
        check(action == .none && state == .declined, "moved away unnoticed, leaving: not overwritten")
        // A new entry looks afresh.
        (action, state) = decide(.consoleOn, current: "bt", .declined)
        check(action == .switchTo(tvOut), "the next console mode goes to the TV again")

        // Thomas' DENON, 29.12.2026: console mode's change to 4K takes the TV away for a moment, while the mode starts. Back
        // within half a minute it isn't plugged in anew: whichever comes last, the window or the output, the sound follows.
        (action, state) = decide(.consoleOn, [speakers, phones], tv: nil, current: "bt")
        check(action == .none && state == .none, "the TV away just as the mode starts: nothing to switch to, nothing declined")
        (action, state) = decide(.look, tv: nil, current: "bt", state)
        check(action == .none && state == .none, "its output back, the window not yet: nothing")
        (action, state) = decide(.look, current: "bt", state)
        check(action == .switchTo(tvOut) && state == .moved(from: "bt", to: "hdmi"), "the window back on it: now the sound goes there")
        (action, state) = decide(.look, [speakers, phones], current: "bt", state)
        check(action == .none && state == .none, "away for a moment after the switch: macOS plays on the headphones")
        (action, state) = decide(.look, current: "bt", state)
        check(action == .switchTo(tvOut) && state == .moved(from: "bt", to: "hdmi"), "and back: on the TV again")
        (action, state) = decide(.look, current: "hdmi", state)
        check(action == .none && state == .moved(from: "bt", to: "hdmi"), "another look: nothing more")
        (action, state) = decide(.look, current: "hdmi")
        check(action == .none && state == .none, "a look with the sound on the TV already: nothing, nothing kept")
        (action, state) = decide(.look, current: "bt", .declined)
        check(action == .none && state == .declined, "a look leaves the player's pick")
        (action, state) = decide(.look, current: "bt", console: false)
        check(action == .none && state == .none, "without console mode a look never switches")
        (action, state) = decide(.look, current: "spk", console: false)
        check(action == .none && state == .none, "nor from the speakers")

        // Leaving.
        let fromPhones = GameAudio.Switched.moved(from: "bt", to: "hdmi")
        (action, state) = decide(.consoleOff, current: "hdmi", fromPhones, console: false)
        check(action == .restore(uid: "bt") && state == .none, "leaving: headphones back")
        (action, state) = decide(.consoleOff, [speakers, tvOut], current: "hdmi", fromPhones, console: false)
        check(action == .none && state == .none, "the old output is gone: nothing, no crash")
        (action, state) = decide(.consoleOff, current: "hdmi", moved, console: false)
        check(action == .none && state == moved, "from the speakers: stays on the TV while it shows Nightforge")
        (action, state) = decide(.consoleOff, current: "hdmi", moved, wants: false, console: false)
        check(action == .restore(uid: "spk") && state == .none, "from the speakers, the player keeps this TV's speakers: back")
        (action, state) = decide(.consoleOff, current: "spk", fromPhones, console: false)
        check(action == .none, "the output isn't Nightforge's switch any more: not touched")
        (action, state) = decide(.consoleOff, current: "hdmi", .none, console: false)
        check(action == .none && state == .none, "nothing was switched: nothing to undo")
        (action, _) = decide(.left, current: "hdmi", moved, console: false)
        check(action == .restore(uid: "spk"), "the window leaving the TV still restores")

        // Defaults.
        let defaults = TestDefaults.suite("console-sound")
        check(ConsoleMode.soundOnTV(defaults), "the switch is on by default")
        defaults.set(false, forKey: ConsoleMode.soundOnTVKey)
        check(!ConsoleMode.soundOnTV(defaults), "and can be turned off")

        if failures == 0 { print("✓ Console sound: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }
}

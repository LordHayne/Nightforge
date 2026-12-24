// Checks which picture console mode chooses on a TV (TVPicture.best) and what it keeps of the player's answers:
// tests/TVPictureTest/run.sh
import Foundation

@main
struct TVPictureTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    typealias Mode = TVPicture.Mode

    /// As large as `width` points, drawn with `pixels`.
    static func mode(_ width: Int, _ pixels: Int, _ hz: Double, usable: Bool = true) -> Mode {
        Mode(width: width, height: width * 9 / 16, pixelWidth: pixels, pixelHeight: pixels * 9 / 16, hz: hz, usable: usable)
    }

    static func main() {
        let full = [60, 50, 30, 25, 24].map { mode(1920, 1920, $0) } + [mode(1920, 1920, 120)]
        let sharp60 = mode(1920, 3840, 60), sharp120 = mode(1920, 3840, 120), sharp144 = mode(1920, 3840, 144)

        // The DENON-AVR on 24.12.2026 at 15:52: 4K in the list, but not for the desktop. Nothing to change to.
        let before = full + [60, 50, 30, 25, 24].map { mode(1920, 3840, $0, usable: false) }
            + [Mode(width: 2048, height: 1080, pixelWidth: 4096, pixelHeight: 2160, hz: 60)]
        check(TVPicture.best(before, now: mode(1920, 1920, 60)) == nil, "4K that macOS doesn't offer for the desktop isn't tried")

        // The same at 15:58, once 4K was there.
        let after = full + [60, 50, 30, 25, 24].flatMap { [mode(1920, 3840, $0), mode(3840, 3840, $0)] } + [mode(3360, 6720, 60), mode(2560, 5120, 60)]
        check(TVPicture.best(after, now: mode(1920, 1920, 60)) == sharp60, "1080p at 60 Hz: 4K, as large as before")
        check(TVPicture.best(after, now: mode(1920, 1920, 120)) == sharp60, "1080p at 120 Hz: 4K at 60 Hz, the games' limit is 60 either way")
        check(TVPicture.best(after, now: mode(3840, 3840, 60)) == sharp60, "4K with everything tiny: 4K in the right size")
        check(TVPicture.best(after, now: sharp60) == nil, "there already: nothing")
        check(TVPicture.best(after, now: mode(2560, 5120, 60)) == nil, "sharp at a size the player chose: stays")

        // The Mac at the TV itself.
        let direct = after + [sharp120, sharp144]
        check(TVPicture.best(direct, now: mode(1920, 1920, 60)) == sharp120, "120 Hz before 144: 60 frames share it evenly")
        check(TVPicture.best(direct, now: sharp60) == sharp120, "4K at 60 Hz where 120 is there: 120")
        check(TVPicture.best(direct, now: sharp144) == nil, "the player's 144 Hz stay")
        check(TVPicture.best(after + [sharp144], now: mode(1920, 1920, 60)) == sharp60, "144 without 120: 60 shares evenly, 144 doesn't")
        check(TVPicture.best(full + [mode(1920, 3840, 59.94), sharp60], now: mode(1920, 1920, 60)) == sharp60, "60 before 59.94")

        // Never a picture that runs slower than 60.
        check(TVPicture.best(full + [mode(1920, 3840, 30), mode(1920, 3840, 24)], now: mode(1920, 1920, 60)) == nil, "4K at 30 Hz only: 1080p at 60 stays")
        check(TVPicture.best(full, now: mode(1920, 1920, 60)) == nil, "a TV without 4K: nothing")
        check(TVPicture.best([], now: mode(1920, 1920, 60)) == nil, "no list: nothing")

        // Not seen: the next best, then none.
        check(TVPicture.best(direct, now: mode(1920, 1920, 60), refused: [sharp120.name]) == sharp60, "120 not seen: 60, which shares evenly")
        check(TVPicture.best(after, now: mode(1920, 1920, 60), refused: [sharp60.name]) == nil, "none seen: the old one stays")

        // The same picture, as macOS names it before and after a change.
        check(sharp60.same(as: mode(1920, 3840, 59.94)), "60 and 59.94 Hz are the same picture")
        check(!sharp60.same(as: sharp120) && !sharp60.same(as: mode(1920, 1920, 60)), "another rate or fewer pixels isn't")
        // A receiver that drops the line at the change (seen on 24.12.2026, 10 to 20 seconds).
        check(!TVPicture.givesUp(drops: 0) && !TVPicture.givesUp(drops: 1), "gone once: tried once more")
        check(TVPicture.givesUp(drops: 2), "gone twice: no third time")
        check(TVPicture.answerWithin > 15 && TVPicture.dropsWithin > 20, "both leave a receiver its time")

        // The signal to the TV, as the display driver has it (the DENON-AVR on 24.12.2026).
        func entries(_ id: Int, external: Bool = true) -> [String: Any] {
            func timing(_ id: Int, _ width: Int, _ height: Int, _ hz: Double) -> [String: Any] {
                ["ID": id, "HorizontalAttributes": ["Active": width, "Total": width + 560],
                 "VerticalAttributes": ["Active": height, "PreciseSyncRate": Int(hz * 65536)]]
            }
            return ["external": external, "DPTimingModeId": id,
                    "TimingElements": [timing(210, 1920, 1080, 120), timing(223, 3840, 2160, 60), timing(230, 1920, 1080, 60)]]
        }
        let uhd = TVSignal.read(entries(223)), fast = TVSignal.read(entries(210)), small = TVSignal.read(entries(230))
        check(uhd == TVSignal(id: 223, width: 3840, height: 2160, hz: 60), "the timing in use is found among all")
        check(TVSignal.read(entries(999)) == nil && TVSignal.read(entries(223, external: false)) == nil && TVSignal.read([:]) == nil,
              "a timing that isn't listed, the Mac's own screen, nothing: no signal")
        check(TVSignal.sure(before: uhd, after: uhd, picture: sharp60), "4K before and after: the TV can't go dark, nobody is asked")
        check(!TVSignal.sure(before: fast, after: uhd, picture: sharp60), "1080p at 120 Hz before: asked")
        check(!TVSignal.sure(before: small, after: small, picture: sharp60), "a signal without room for 4K: asked")
        check(!TVSignal.sure(before: uhd, after: uhd, picture: sharp120), "a signal slower than the picture: asked")
        check(!TVSignal.sure(before: nil, after: uhd, picture: sharp60) && !TVSignal.sure(before: uhd, after: nil, picture: sharp60)
              && !TVSignal.sure(before: nil, after: nil, picture: sharp60), "unknown: asked")

        // What is kept, for each TV and picture.
        let defaults = TestDefaults.suite("tv-picture")
        TVSettings.setFullScreen(true, for: "TV A", in: defaults)
        check(!TVSettings.pictureSeen(sharp60.name, "TV A", in: defaults) && TVSettings.refusedPictures("TV A", in: defaults).isEmpty, "not asked yet")
        TVSettings.setPicture(sharp120.name, seen: false, for: "TV A", in: defaults)
        TVSettings.setPicture(sharp60.name, seen: true, for: "TV A", in: defaults)
        check(TVSettings.refusedPictures("TV A", in: defaults) == [sharp120.name], "the one not seen isn't tried again")
        check(TVSettings.pictureSeen(sharp60.name, "TV A", in: defaults), "the one seen isn't asked about again")
        check(TVSettings.refusedPictures("TV B", in: defaults).isEmpty && !TVSettings.pictureSeen(sharp60.name, "TV B", in: defaults), "another TV is asked on its own")
        check(TVSettings.fullScreen("TV A", in: defaults) == true, "the TV's other settings stay")

        check(TVPicture.allowed(defaults), "on without a word from anybody")
        defaults.set(false, forKey: TVPicture.key)
        check(!TVPicture.allowed(defaults), "the hidden way out")

        if failures > 0 { print("\(failures) failed"); exit(1) }
        print("TV picture: all checks passed")
    }
}

// Checks when MetalFX upscales: Retina or not, a TV at 1920x1080, a profile's veto, "Fastest" and
// "Automatic", and the case of Deliver Us Mars (13.12.2026): tests/MetalFXRuleTest/run.sh
import Foundation

@main
struct MetalFXRuleTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func profile(_ json: String) -> GameProfile? {
        try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8))
    }

    static func preset(_ preset: GraphicsPreset) -> GameOptions {
        var options = GameOptions()
        options.choose(preset)
        return options
    }

    static func main() {
        TestDefaults.useWorkFolder()
        // MARK: the pure rule
        check(MetalFXRule.automatic(sharpAndSmooth: true, profileForbids: false, retina: true), "Automatic, Retina: on")
        check(!MetalFXRule.automatic(sharpAndSmooth: true, profileForbids: false, retina: false), "Automatic, no Retina (TV 1920x1080): off")
        check(!MetalFXRule.automatic(sharpAndSmooth: true, profileForbids: true, retina: true), "Automatic, profile veto: off")
        check(!MetalFXRule.automatic(sharpAndSmooth: false, profileForbids: false, retina: true), "Automatic, 'Sharp & smooth' switched off: off")
        check(MetalFXRule.fastest(profileForbids: false, retina: true), "Fastest, Retina: on")
        check(!MetalFXRule.fastest(profileForbids: false, retina: false), "Fastest, no Retina: off, it would only cost frame rate")
        check(!MetalFXRule.fastest(profileForbids: true, retina: true), "Fastest, profile veto: off")
        check(!MetalFXRule.fastest(profileForbids: true, retina: false), "Fastest, veto and no Retina: off")
        check(MetalFXRule.balanced(profileForbids: false) && !MetalFXRule.balanced(profileForbids: true), "Balanced as before")

        // MARK: through the options
        let veto = profile(#"{"metalFX": false}"#)
        Hardware.set(.init(retina: true, lowPower: false))
        check(preset(.fastest).resolved(refreshRate: 120, profile: nil).upscaling == .on, "Fastest on a Retina screen: MetalFX on")
        check(preset(.fastest).resolved(refreshRate: 120, profile: nil).frameLimit == 0, "Fastest: no limit")
        check(preset(.fastest).resolved(refreshRate: 120, profile: veto).upscaling == .off, "Fastest on Retina with a veto: off")
        check(GameOptions().effectiveUpscaling(profile: nil), "Automatic on Retina: on")
        check(!GameOptions().effectiveUpscaling(profile: veto), "Automatic on Retina with a veto: off")

        Hardware.set(.init(retina: false, lowPower: false))
        let tv = preset(.fastest).resolved(refreshRate: 60, profile: nil)
        check(tv.upscaling == .off && tv.frameLimit == 0, "Fastest on a TV at 1920x1080: no MetalFX, still no limit")
        check(!GameOptions().effectiveUpscaling(profile: nil), "Automatic on a TV at 1920x1080: off")

        // What the player chose is not changed: MetalFX on by hand stays on, even without Retina.
        var chosen = GameOptions()
        chosen.preset = .custom
        chosen.upscaling = .on
        check(chosen.effectiveUpscaling(profile: nil) && chosen.resolved(refreshRate: 60, profile: nil).upscaling == .on, "Custom, MetalFX on by hand: stays on")
        chosen.upscaling = .off
        Hardware.set(.init(retina: true, lowPower: false))
        check(!chosen.effectiveUpscaling(profile: nil), "Custom, MetalFX off by hand: stays off")

        // MARK: Deliver Us Mars, 13.12.: D3DMetal, display 1920x1080 at 60 Hz, no profile of its own, Automatic.
        // MetalFX was off because the screen has no Retina pixels, not because of a profile; the rule is right.
        Hardware.set(.init(retina: false, lowPower: false))
        let mars = profile(#"{"frameLimit": 60}"#)
        check(!GameOptions().effectiveUpscaling(profile: mars), "Deliver Us Mars on the TV: Automatic keeps MetalFX off")
        check(GameOptions().effectiveFrameLimit(displayRefreshRate: 60, profile: nil) == 60, "… with 60 FPS at 60 Hz")
        Hardware.set(.init(retina: true, lowPower: false))
        check(GameOptions().effectiveUpscaling(profile: mars), "Deliver Us Mars on the Mac's own screen: MetalFX on")

        if failures > 0 { print("\(failures) failure(s)"); exit(1) }
        print("MetalFXRuleTest: all checks passed")
    }
}

// Checks Compatibility: which level each kind of game gets, the chips read from test notes, every
// game in the profile list getting a level, and the badge colours' contrast:
// tests/CompatibilityTest/run.sh
import AppKit
import SwiftUI

@main
struct CompatibilityTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func profile(_ json: String) -> GameProfile {
        try! JSONDecoder().decode(GameProfile.self, from: Data(json.utf8))
    }

    static func analysis(_ apis: Set<GameAnalysis.API>, antiCheat: [String] = []) -> GameAnalysis {
        var analysis = GameAnalysis()
        analysis.apis = apis
        analysis.antiCheat = antiCheat
        return analysis
    }

    static func level(_ facts: Compatibility.Facts) -> Compatibility.Level { Compatibility.rate(facts).level }

    /// WCAG contrast of two sRGB colours.
    static func contrast(_ a: NSColor, _ b: NSColor) -> Double {
        func luminance(_ c: NSColor) -> Double {
            func channel(_ v: CGFloat) -> Double {
                let v = Double(v)
                return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(c.redComponent) + 0.7152 * channel(c.greenComponent) + 0.0722 * channel(c.blueComponent)
        }
        let (l1, l2) = (luminance(a), luminance(b))
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    static func srgb(_ color: Color) -> NSColor { NSColor(color).usingColorSpace(.sRGB)! }

    /// `color` at `opacity` over `base`, as the badge's tint lies on the night background.
    static func blend(_ color: NSColor, _ opacity: CGFloat, over base: NSColor) -> NSColor {
        NSColor(srgbRed: color.redComponent * opacity + base.redComponent * (1 - opacity),
                green: color.greenComponent * opacity + base.greenComponent * (1 - opacity),
                blue: color.blueComponent * opacity + base.blueComponent * (1 - opacity), alpha: 1)
    }

    static func main() throws {
        typealias Facts = Compatibility.Facts
        let blocked = AntiCheatBlock(antiCheat: ["BattlEye"], geforceNow: nil)
        let streamable = AntiCheatBlock(antiCheat: ["BattlEye"], geforceNow: "42")

        // What stops a game.
        check(level(Facts(vrOnly: true)) == .notYet, "a VR game waits for the headset, it isn't \"doesn't run\"")
        check(Compatibility.rate(Facts(vrOnly: true)).note == L10n.t("VR game. Nightforge can't use a headset yet."), "…and says what is missing")
        check(level(Facts(antiCheatBlock: blocked)) == .no, "blocking anti-cheat doesn't run")
        let cloud = Compatibility.rate(Facts(antiCheatBlock: streamable))
        check(cloud.level == .no && cloud.note?.contains("GeForce Now") == true, "a streamable game points to GeForce Now")
        check(level(Facts(platform: .mac, antiCheatBlock: blocked)) == .great, "the Mac version isn't stopped by the Windows anti-cheat")

        // Doesn't start yet: "doesn't run", with the profile's reason; the cloud and the test chip beside it.
        let reason = "Hangs under Rosetta."
        let later = AntiCheatBlock(antiCheat: [], geforceNow: nil, notYet: reason)
        let laterCloud = AntiCheatBlock(antiCheat: [], geforceNow: "42", notYet: reason)
        let tested = profile(#"{"source": "mac", "notYet": "Hangs under Rosetta.", "note": "Tested on M5, winecx: no window"}"#)
        let notYet = Compatibility.rate(Facts(antiCheatBlock: later, profile: tested))
        check(notYet.level == .notYet && notYet.note == reason && notYet.testedOn == ["M5"], "not yet: no, with the reason and the chip: \(String(describing: notYet.note))")
        let notYetCloud = Compatibility.rate(Facts(antiCheatBlock: laterCloud, profile: tested))
        check(notYetCloud.note == reason + " " + L10n.t("Playable on GeForce Now instead."), "…and the cloud as the way: \(String(describing: notYetCloud.note))")
        check(level(Facts(profile: tested)) == .notYet, "the profile alone says it, where no block is at hand")
        check(level(Facts(platform: .mac, antiCheatBlock: later, profile: tested)) == .great, "the Mac version doesn't wait for the engine")
        check(level(Facts(antiCheatBlock: later, profile: tested, ownRating: GameRating(good: true, issues: []))) == .notYet, "no rating of the player's beats it")
        check(Compatibility.Level.notYet.stopsGame && Compatibility.Level.no.stopsGame && !Compatibility.Level.untested.stopsGame
              && !Compatibility.Level.great.stopsGame, "what stops a game, for good or not yet")
        check(Compatibility.Level.notYet.label != Compatibility.Level.no.label && Compatibility.Level.notYet.label == L10n.t("Doesn't start yet"),
              "not yet has words of its own, not \"doesn't run\"")
        check(level(Facts(platform: .mac, vrOnly: true)) == .notYet, "a VR game waits, even on the Mac version")
        check(level(Facts(vrOnly: true, antiCheatBlock: blocked)) == .no, "what anti-cheat stops for good stays \"no\", headset or not")
        check(level(Facts(vrOnly: true, antiCheatBlock: later)) == .notYet, "VR and not yet: not yet")

        // What a game needs.
        check(level(Facts(analysis: analysis([.d3d12]))) == .tweaks, "DirectX 12 only runs with tweaks")
        let online = Compatibility.rate(Facts(analysis: analysis([.d3d11], antiCheat: ["Easy Anti-Cheat"])))
        check(online.level == .tweaks && online.note?.contains("Easy Anti-Cheat") == true, "online-only anti-cheat runs with tweaks and says which")
        let cleared = profile(#"{"source": "mac", "antiCheat": []}"#)
        check(level(Facts(profile: cleared, analysis: analysis([.d3d11], antiCheat: ["Easy Anti-Cheat"]))) == .great,
              "a Mac profile clearing the anti-cheat runs great")
        let umu = profile(#"{"source": "umu", "winetricks": ["xact"]}"#)
        check(level(Facts(profile: umu)) == .tweaks, "an umu profile with fixes runs with tweaks")
        check(level(Facts(profile: profile(#"{"source": "umu", "saves": []}"#))) == .untested, "save folders alone aren't a fix")
        check(level(Facts(learnedFixes: true)) == .tweaks, "learned fixes run with tweaks")
        check(level(Facts(launch: (index: 1, confirmed: true))) == .tweaks, "a fallback way to start runs with tweaks")

        // What shows it runs.
        check(level(Facts(platform: .mac)) == .great, "the Mac version runs great")
        let mac = Compatibility.rate(Facts(profile: profile(#"{"source": "umu+mac", "graphics": "dxmt", "note": "Tested on M5 and M3 Pro, M5 again"}"#)))
        check(mac.level == .great, "Nightforge's own profile runs great, fixes and all")
        check(mac.testedOn == ["M5", "M3 Pro"], "chips from the note: \(mac.testedOn)")
        check(level(Facts(launch: (index: 0, confirmed: true))) == .great, "a clean confirmed start runs great")
        check(level(Facts(launch: (index: 0, confirmed: false))) == .untested, "an unconfirmed start stays untested")
        check(level(Facts()) == .untested, "nothing known is untested")
        check(Compatibility.chips(in: "MetalFX on, 4K") == [], "no chips in an ordinary note")

        // How it ran for the player beats what the files say, but not what stops the game.
        let well = GameRating(good: true), badly = GameRating(good: false), choppy = GameRating(good: false, issues: [.stutters, .sound])
        let said = Compatibility.rate(Facts(analysis: analysis([.d3d12]), ownRating: well))
        check(said.level == .great && said.note == L10n.t("You said it runs well."), "\"runs well\" beats Direct3D 12 only")
        check(Compatibility.rate(Facts(ownRating: badly)).note == L10n.t("You said it didn't run well."), "\"not well\" without chips")
        let issues = Compatibility.rate(Facts(platform: .mac, ownRating: choppy))
        check(issues.level == .tweaks && issues.note == L10n.t("You said: %@.", GameRating.Issue.stutters.label + ", " + GameRating.Issue.sound.label),
              "\"not well\" names its chips in their order, even for a Mac version: \(issues.note ?? "nil")")
        check(level(Facts(antiCheatBlock: blocked, ownRating: well)) == .no && level(Facts(vrOnly: true, ownRating: well)) == .notYet,
              "what stops the game beats the player's word")

        // What counts as a fix: anything that changes how the game starts.
        let fixes = [#""graphics": "dxvk""#, #""arguments": ["-dx11"]"#, #""dllOverrides": {"xinput1_3": "native"}"#,
                     #""registry": [{"key": "HKCU\\Software\\Game"}]"#, #""windowsVersion": "win7""#, #""winetricks": ["vcrun2019"]"#,
                     #""metalFX": false"#, #""frameLimit": 30"#, #""vulkanSamplers": 1024"#, #""avx": false"#,
                     #""fileEdits": [{"path": "a.ini", "find": "x", "replace": "y"}]"#,
                     #""iniSettings": [{"root": "documents", "path": "a.ini", "section": "s", "values": {"k": "v"}}]"#, #""retina": true"#]
        for fix in fixes {
            check(profile("{" + fix + "}").hasFixes, "a fix: \(fix)")
        }
        let none = [#""arguments": []"#, #""winetricks": []"#, #""metalFX": true"#, #""avx": true"#, #""retina": false"#,
                    #""saves": []"#, #""antiCheat": ["BattlEye"]"#, #""note": "Tested on M5""#]
        for empty in none {
            check(!profile("{" + empty + "}").hasFixes, "no fix: \(empty)")
        }
        check(profile(#"{"source": "mac"}"#).fromNightforge && profile(#"{"source": "umu+mac"}"#).fromNightforge,
              "Nightforge's own profiles, alone or on top of umu")
        check(!profile(#"{"source": "umu"}"#).fromNightforge && !profile(#"{"source": "macos"}"#).fromNightforge && !profile("{}").fromNightforge,
              "not Nightforge's own")
        let held = Compatibility.rate(Facts(profile: profile(#"{"source": "mac", "antiCheat": ["EAC"]}"#),
                                            analysis: analysis([.d3d11], antiCheat: ["Easy Anti-Cheat"])))
        check(held.level == .tweaks, "a Mac profile that keeps the anti-cheat doesn't clear it")
        let dx12 = Compatibility.rate(Facts(profile: profile(#"{"source": "mac", "note": "M4 Max"}"#), analysis: analysis([.d3d12])))
        check(dx12.level == .tweaks && dx12.testedOn == ["M4 Max"], "Direct3D 12 only keeps the chips it was tested on")
        check(Compatibility.chips(in: "M1, M10, M2 Ultra, M3 Pro and M3 Max; not M0, XM5 or M5X") == ["M1", "M10", "M2 Ultra", "M3 Pro", "M3 Max"],
              "every chip name, nothing that only looks like one: \(Compatibility.chips(in: "M1, M10, M2 Ultra, M3 Pro and M3 Max; not M0, XM5 or M5X"))")
        check(Compatibility.chips(in: nil).isEmpty, "no note, no chips")
        check(Set(Compatibility.Level.allCases.map(\.label)).count == 5, "every level has its own words")

        // For a game in the library: what the game itself says goes in (nothing kept about it here).
        var vr = Game(appID: 9_999_901, name: "VR", bottle: Engine.bottle, steamRoot: Engine.bottle.url, steamExeWindowsPath: "",
                      installDir: Engine.bottle.url, sizeOnDisk: 0)
        vr.isVROnly = true
        check(Compatibility.of(vr, profile: nil, analysis: nil).level == .notYet, "a VR game in the library")
        var macGame = vr
        macGame.isVROnly = false
        macGame.platform = .mac
        check(Compatibility.of(macGame, profile: nil, analysis: analysis([.d3d12])).level == .great, "a Mac version in the library")

        // Every game in the shipped list gets a level, and the list's own Mac profiles run great.
        struct Document: Decodable { let games: [String: GameProfile] }
        let document = try JSONDecoder().decode(Document.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
        var counts: [Compatibility.Level: Int] = [:]
        for (_, game) in document.games {
            let rating = Compatibility.rate(Facts(profile: game))
            counts[rating.level, default: 0] += 1
            if game.source == "mac" && game.antiCheat == nil && game.notYet == nil { check(rating.level == .great, "\(game.name ?? "?"): Mac profile runs great") }
            if let reason = game.notYet { check(rating.level == .notYet && rating.note?.hasPrefix(L10n.t(reason)) == true, "\(game.name ?? "?"): doesn't start yet, with its reason") }
        }
        check(counts.values.reduce(0, +) == document.games.count, "every game has a level")
        if let l4d2 = document.games["550"] { check(Compatibility.rate(Facts(profile: l4d2)).testedOn == ["M5"], "Left 4 Dead 2 tested on M5") }
        print("Profile list: " + Compatibility.Level.allCases.map { "\($0.rawValue) \(counts[$0] ?? 0)" }.joined(separator: ", "))

        // Badge text on its tint over night, and on night itself: at least 4.5:1.
        let night = srgb(Theme.night)
        for level in Compatibility.Level.allCases {
            let color = srgb(level.color)
            let onNight = contrast(color, night), onTint = contrast(color, blend(color, 0.15, over: night))
            check(onNight >= 4.5 && onTint >= 4.5, "\(level.rawValue): contrast \(onNight) on night, \(onTint) on its tint")
        }
        check(Set(Compatibility.Level.allCases.map(\.symbol)).count == 5, "every level has its own icon")

        // "Welcome back": what's kept the moment it's chosen.
        check(GameRating.choice(good: false, issues: []).good == false && GameRating.choice(good: false, issues: []).issues.isEmpty,
              "\"Not well\" alone is kept as soon as it's pressed")
        check(GameRating.choice(good: false, issues: [.sound, .crashed]).issues == [.crashed, .sound], "with the chips picked, in their order")
        check(GameRating.choice(good: true, issues: [.sound]).issues.isEmpty, "\"Well\" has no chips")
        var unconfirmed = Compatibility.Facts(platform: .windows, profile: nil, analysis: analysis([.d3d9]))
        unconfirmed.launch = (index: 0, confirmed: false)
        check(level(unconfirmed) != .great, "a start not confirmed (no frames yet) isn't \"Runs great\"")

        if failures > 0 {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ Compatibility")
    }
}

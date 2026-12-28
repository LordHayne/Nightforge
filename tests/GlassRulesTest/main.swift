// tests/GlassRulesTest/run.sh
import AppKit
import SwiftUI

struct RGB {
    var r, g, b: Double

    @MainActor init(_ color: Color) {
        var it = NSColor.black
        NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance { it = NSColor(color).usingColorSpace(.sRGB)! }
        (r, g, b) = (it.redComponent, it.greenComponent, it.blueComponent)
    }

    init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }

    /// `self` laid over `below`.
    func over(_ below: RGB, _ alpha: Double) -> RGB {
        RGB(r * alpha + below.r * (1 - alpha), g * alpha + below.g * (1 - alpha), b * alpha + below.b * (1 - alpha))
    }

    var luminance: Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// WCAG's contrast: 4.5 is what small text needs, 3 what large text needs.
    func contrast(to other: RGB) -> Double {
        let (a, b) = (luminance, other.luminance)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

@main struct Main {
    @MainActor static var failures = 0

    @MainActor static func check(_ condition: Bool, _ message: String) {
        if !condition { failures += 1; print("✗ \(message)") }
    }

    /// The numbers behind the checks, for docs/AUDIT-0.4-TEXTE.md: with NIGHTFORGE_CONTRAST_OUT set.
    @MainActor static func say(_ name: String, _ how: String, _ ink: RGB, _ muted: RGB, _ grounds: [RGB]) {
        guard ProcessInfo.processInfo.environment["NIGHTFORGE_CONTRAST_OUT"] != nil else { return }
        let rows = grounds.map { String(format: "white %.1f quiet %.1f", ink.contrast(to: $0), muted.contrast(to: $0)) }
        print(name, how, rows.joined(separator: " | "))
    }

    @MainActor static func main() {
        _ = NSApplication.shared
        let white = RGB(1, 1, 1), night = RGB(Theme.night), slate = RGB(Theme.slate), ink = RGB(Theme.ink), muted = RGB(Theme.mutedColor)
        // AppKit gives the high-contrast appearance only to windows, never by name: the rule's own colour.
        let quiet = GlassRules.muted(strong: true), strong = RGB(quiet.red, quiet.green, quiet.blue)

        // As designed while neither setting is on.
        check(GlassRules.veil(Glass.leaf.veil, solid: false) == Glass.leaf.veil, "the glass keeps its veil")
        check(GlassRules.veil(Glass.pane.veil, solid: true) == 1...1, "Reduce transparency: nothing shines through")
        check(GlassRules.badge(solid: false) == 0.75 && GlassRules.badge(solid: true) == 1, "a cover's sign")
        let rim = GlassRules.rim(0.34, strong: false)
        check(zip(rim, [0.34, 0.085, 0.034, 0.136]).allSatisfy { abs($0 - $1) < 0.0001 }, "the rim as designed: \(rim)")
        check(GlassRules.rim(0.34, strong: true).allSatisfy { $0 >= 0.6 }, "Increase contrast: a rim all around")
        if !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast {
            check(abs(muted.r - 0x9A / 255) < 0.002 && abs(muted.g - 0xA3 / 255) < 0.002 && abs(muted.b - 0xAF / 255) < 0.002, "the quiet text as designed: \(muted)")
        }

        var dialog = EnvironmentValues()
        dialog.onDialogGlass = true
        check(Theme.muted.resolve(in: EnvironmentValues()) == Theme.mutedColor && Theme.muted.resolve(in: dialog) == Theme.dialogMuted, "lighter on a dialog's glass, only there")
        check(RGB(Theme.dialogMuted).luminance > muted.luminance, "and it is the lighter one")

        // The words on the plain night blue.
        for (name, color, least) in [("ink", ink, 7.0), ("muted", muted, 4.5), ("muted in a dialog", RGB(Theme.dialogMuted), 7.0), ("muted with more contrast", strong, 7.0), ("sodium", RGB(Theme.sodium), 4.5),
                                     ("errorText", RGB(Theme.errorText), 4.5), ("warning", RGB(Theme.warning), 4.5), ("runsNot", RGB(Theme.runsNot), 4.5),
                                     ("runsNotYet", RGB(Theme.runsNotYet), 4.5)] {
            for (where_, ground) in [("night", night), ("slate", slate)] {
                check(color.contrast(to: ground) >= least, "\(name) on \(where_): \(color.contrast(to: ground))")
            }
        }
        // On a button in sodium or red.
        for (name, tint) in [("sodium", Theme.sodium), ("danger", Theme.danger), ("ink", Theme.ink)] {
            check(night.contrast(to: RGB(tint)) >= 4.5, "the words on a \(name) button: \(night.contrast(to: RGB(tint)))")
        }

        // Frosted glass isn't here: an offscreen drawing gives a material's grey without what lies behind it.
        // The menu's card over a game, nothing blurred, a white picture behind it: its white text at the top and at the bottom.
        for solid in [false, true] {
            let veil = GlassRules.veil(Glass.leaf.veil, solid: solid)
            let top = white.over(slate.over(white, veil.lowerBound), 0.06), bottom = white.over(night.over(white, veil.upperBound), 0.02)
            say("card", solid ? "solid" : "clear", ink, muted, [top, bottom])
            check(ink.contrast(to: top) >= 4.5 && ink.contrast(to: bottom) >= 4.5, "the menu's card over a white picture")
            check(muted.contrast(to: top) >= (solid ? 4.5 : 3), "the card's quiet text: \(muted.contrast(to: top))")
        }
        let sign = white.over(night.over(white, GlassRules.badge(solid: false)), 0.11)
        say("cover sign", "clear", ink, muted, [sign])
        check(ink.contrast(to: sign) >= 4.5, "a cover's sign on a white cover: \(ink.contrast(to: sign))")

        print(failures == 0 ? "✓ Glass: contrast and macOS's display settings" : "✗ \(failures) failures")
        exit(failures == 0 ? 0 : 1)
    }
}

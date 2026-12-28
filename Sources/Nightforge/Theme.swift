import AppKit
import SwiftUI

/// Theme.muted: asks where it is drawn (`glassDialogBackground`).
struct QuietInk: ShapeStyle {
    private var instead: Color?

    /// Another colour while `on`, the quiet one otherwise.
    func or(_ color: Color, when on: Bool) -> QuietInk {
        var ink = self
        ink.instead = on ? color : nil
        return ink
    }

    func resolve(in environment: EnvironmentValues) -> Color { color(dialog: environment.onDialogGlass) }

    /// The plain colour, for a text inside another one (tests/test_quiet_ink.py).
    func color(dialog: Bool) -> Color { instead ?? (dialog ? Theme.dialogMuted : Theme.mutedColor) }
}

private struct OnDialogGlassKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True for everything in a dialog.
    var onDialogGlass: Bool {
        get { self[OnDialogGlassKey.self] }
        set { self[OnDialogGlassKey.self] = newValue }
    }
}

/// "Nightforge": a deep night-blue room lit by a single sodium-vapour lamp.
enum Theme {
    static let night = Color(red: 0x0F / 255, green: 0x14 / 255, blue: 0x1C / 255)   // #0F141C
    static let sodium = Color(red: 0xFF / 255, green: 0xB3 / 255, blue: 0x47 / 255)  // #FFB347
    static let ink = Color(red: 0xF3 / 255, green: 0xF1 / 255, blue: 0xEC / 255)     // #F3F1EC
    /// #9AA3AF; lighter with macOS's "Increase contrast" (GlassRules), which AppKit tells by the appearance's high-contrast twin.
    static let mutedColor = quiet(dialog: false)
    /// The same words on a dialog's glass: #B4BCC7.
    static let dialogMuted = quiet(dialog: true)
    /// The quiet text's colour where it stands: `dialogMuted` in a dialog, `mutedColor` anywhere else.
    static let muted = QuietInk()

    private static func quiet(dialog: Bool) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let strong = appearance.bestMatch(from: [.darkAqua, .accessibilityHighContrastDarkAqua]) == .accessibilityHighContrastDarkAqua
                || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            let muted = GlassRules.muted(strong: strong, dialog: dialog)
            return NSColor(srgbRed: muted.red, green: muted.green, blue: muted.blue, alpha: 1)
        })
    }
    static let slate = Color(red: 0x1C / 255, green: 0x24 / 255, blue: 0x30 / 255)   // #1C2430

    // How well a game runs (Compatibility). Never on their own: an icon and a word go with them.
    // "With tweaks" is a paler amber than sodium, which stays for the one main action and focus.
    static let runsGreat = Color(red: 0x7E / 255, green: 0xE2 / 255, blue: 0xA0 / 255)       // #7EE2A0
    static let runsWithTweaks = Color(red: 0xE8 / 255, green: 0xC6 / 255, blue: 0x8A / 255)  // #E8C68A
    static let runsNot = Color(red: 0xFF / 255, green: 0x9E / 255, blue: 0x94 / 255)         // #FF9E94
    /// "Doesn't start yet": a warmer amber than "with tweaks", calmer than the red of a game that never runs.
    static let runsNotYet = Color(red: 0xF2 / 255, green: 0xA6 / 255, blue: 0x5A / 255)      // #F2A65A

    /// Nightforge's own share in the storage bar, beside the games in sodium (as in the design).
    static let storageNightforge = Color(red: 0x8C / 255, green: 0xA8 / 255, blue: 0xDB / 255)  // #8CA8DB

    /// A button that deletes something (Uninstall, Remove Everything), the design's `dangerBtn`.
    static let danger = Color(red: 0xFF / 255, green: 0x6B / 255, blue: 0x5E / 255)  // #FF6B5E
    /// A warning sign in a dialog: the paler amber, so sodium stays the main action's.
    static let warning = runsWithTweaks
    /// Text that says something failed: paler than `danger`, readable on the night blue.
    static let errorText = Color(red: 0xFF / 255, green: 0x9E / 255, blue: 0x94 / 255)  // #FF9E94

    /// Wide, heavy display face for titles and the play button. Views take it through `.displayFont(_:)`,
    /// which adds "Larger text".
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.expanded) }

    /// Set by TVLayout: 5 % on a TV. The window's edges and what's measured from them.
    static var margins = TVRules.normal
    static var focusRing = TVRules.ringWidth(onTV: false)
    static var gutter: CGFloat { margins.side }
}

/// The N beside the name in the top bar: the app icon's three pieces in brushed silver, with the
/// blue light seam along the slab. BrandArt draws the big one, in brushed metal (the loading
/// screen, GameBackdrop; the app icon).
struct NightforgeMark: View {
    static let seamColor = Color(red: 0.18, green: 0.48, blue: 1)

    var body: some View {
        ZStack {
            NightforgeMarkShape()
                .fill(LinearGradient(colors: [Theme.ink, Theme.mutedColor], startPoint: .top, endPoint: .bottom))
            NightforgeMarkShape.Seam()
                .stroke(Self.seamColor, style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .shadow(color: Self.seamColor.opacity(0.8), radius: 2)
        }
        .aspectRatio(BrandArt.glyphSize.width / BrandArt.glyphSize.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct NightforgeMarkShape: Shape {
    static func point(_ p: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + p.x / BrandArt.glyphSize.width * rect.width, y: rect.minY + p.y / BrandArt.glyphSize.height * rect.height)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for piece in BrandArt.pieces {
            path.addLines(piece.map { Self.point($0, in: rect) })
            path.closeSubpath()
        }
        return path
    }

    /// The light seam along the slab's lower edge.
    struct Seam: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: NightforgeMarkShape.point(BrandArt.seam.0, in: rect))
            path.addLine(to: NightforgeMarkShape.point(BrandArt.seam.1, in: rect))
            return path
        }
    }
}

enum Format {
    static func bytes(_ bytes: Int64) -> String {
        bytes > 0 ? bytes.formatted(.byteCount(style: .file).locale(L10n.locale)) : "–"
    }

    /// "38%", in German "38 %", as each language writes it.
    static func percent(_ whole: Int) -> String { L10n.t("%ld%%", whole) }

    /// Room on a disk: none left is "0 GB", not the dash of a size nobody knows.
    static func room(_ bytes: Int64) -> String { bytes > 0 ? Self.bytes(bytes) : "0 GB" }

    static func relative(_ date: Date) -> String { relative(date, now: Date()) }

    /// "2 hours ago" – and "just now" within a minute either way: a date a moment ahead of the clock
    /// (a game that has just ended) would otherwise say "in 0 seconds".
    static func relative(_ date: Date, now: Date) -> String {
        if abs(date.timeIntervalSince(now)) < 60 { return L10n.t("just now") }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = L10n.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func playtime(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) " + L10n.t("min") }
        let hours = Double(minutes) / 60
        let amount = hours.formatted(.number.precision(.fractionLength(0...1)).locale(L10n.locale))
        return amount + " " + (amount == "1" ? L10n.t("hr") : L10n.t("hrs"))
    }
}

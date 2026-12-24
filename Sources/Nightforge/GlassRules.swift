import Foundation

/// What macOS's "Reduce transparency" and "Increase contrast" (System Settings › Accessibility › Display) change on
/// Nightforge's glass and its quiet text. With neither on, everything looks as designed.
/// SwiftUI's materials and SheetBackdrop follow both by themselves; the glass drawn by hand needs these.
enum GlassRules {
    /// How much of the night blue lies over what shines through thick glass: all of it with "Reduce transparency".
    static func veil(_ veil: ClosedRange<Double>, solid: Bool) -> ClosedRange<Double> { solid ? 1...1 : veil }

    /// The same for a small sign on a cover.
    static func badge(solid: Bool) -> Double { solid ? 1 : 0.75 }

    /// The rim's light from top to bottom, for `top` at its brightest: nearly gone in the middle, and an even line with "Increase contrast".
    static func rim(_ top: Double, strong: Bool) -> [Double] {
        if strong { return Array(repeating: max(top, 0.6), count: 4) }
        return [top, top * 0.25, top * 0.1, top * 0.4]
    }

    /// Theme.muted, #9AA3AF, and a lighter one with "Increase contrast", #C9CFD8. `dialog`: on a dialog's glass, where the
    /// usual one came to 3.2 to 4.0 : 1, it is #B4BCC7.
    static func muted(strong: Bool, dialog: Bool = false) -> (red: Double, green: Double, blue: Double) {
        let hex: (Double, Double, Double) = strong ? (0xC9, 0xCF, 0xD8) : dialog ? (0xB4, 0xBC, 0xC7) : (0x9A, 0xA3, 0xAF)
        return (hex.0 / 255, hex.1 / 255, hex.2 / 255)
    }
}

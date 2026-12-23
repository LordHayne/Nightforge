import CoreGraphics

/// The sizes "Larger text" can have, in one place, and which one counts when (docs/ROADMAP.md, 0.4).
/// Nightforge's text is 10 to 15 pt (body 13 pt) and the window is 1920 × 1080 points on a TV, seen
/// from the couch at about three metres. The usual 10-foot rule asks for text of roughly 1/150 of the
/// distance in height, which is about 20 mm – around 30 pt on a 55 inch screen. Nightforge's layouts
/// don't carry that, so the two TV steps are the largest that still hold at 1080p (checked in
/// tests/TextScaleRenderTest): body text at 17.5 pt and at 21 pt, the smallest captions at 13.5 and 16 pt.
enum TextLevels {
    /// On a Mac screen, as before: off is the normal size, on is 18 % larger.
    static let normal: CGFloat = 1
    static let larger: CGFloat = 1.18
    /// On a TV by itself: a third larger, readable from the couch.
    static let tv: CGFloat = 1.35
    /// On a TV with the switch on: clearly one step more.
    static let tvLarger: CGFloat = 1.6

    /// Which size counts: the player's switch steps up from the base of the screen, a TV's base is already larger.
    static func scale(setting: Bool, onTV: Bool) -> CGFloat {
        switch (onTV, setting) {
        case (true, true): return tvLarger
        case (true, false): return tv
        case (false, true): return larger
        case (false, false): return normal
        }
    }

    /// The top bar on a TV: a touch larger than the text around it, buttons and symbols included (Thomas, 24.12.2026: "a
    /// nuance"; its text grew from the couch, its buttons and symbols didn't). On a Mac's screen it stays as it is.
    static let tvBar: CGFloat = 1.12

    /// How much larger the bar's buttons are at this text size: only a TV's sizes lie above `larger`.
    static func bar(textScale: CGFloat) -> CGFloat { textScale > larger ? tvBar : 1 }

    /// The bar's text: with "Larger text" on a TV it is large enough, and would crowd a small window.
    static func barText(textScale: CGFloat) -> CGFloat { max(textScale, min(textScale * bar(textScale: textScale), tvLarger)) }

    /// A symbol alone in one of the bar's round buttons.
    static func barSymbol(_ size: CGFloat, bar: CGFloat) -> CGFloat { bar > 1 ? size * 1.3 : size }

    /// A dialog's width at this text size: grows with the text so what's in it keeps its room, but never
    /// past the window less `margin` on each side. A window not yet known (0) leaves the width alone.
    static func width(_ base: CGFloat, scale: CGFloat, window: CGFloat, margin: CGFloat = 40) -> CGFloat {
        let wanted = base * scale
        guard window > 0 else { return wanted }
        return min(wanted, max(base * 0.6, window - 2 * margin))
    }
}

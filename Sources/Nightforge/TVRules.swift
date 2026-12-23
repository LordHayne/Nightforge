import CoreGraphics

/// How Nightforge's layout changes on a TV, without the views. Read from three metres away and
/// with a set that may cut off the outer 5 % (overscan can't be asked for on macOS), so: margins of
/// 5 %, the larger text by itself (TextLevels) and a thicker highlight (docs/ENTWURF-KONSOLE.md, section 3).
enum TVRules {
    struct Margins: Equatable {
        var side: CGFloat
        var top: CGFloat
        var bottom: CGFloat
    }

    static let normal = Margins(side: 56, top: 36, bottom: 22)

    /// 5 % of the screen on a TV, never less than the normal margins.
    static func margins(onTV: Bool, screen: CGSize) -> Margins {
        guard onTV else { return normal }
        return Margins(side: max(normal.side, (screen.width * 0.05).rounded()),
                       top: max(normal.top, (screen.height * 0.05).rounded()),
                       bottom: max(normal.bottom, (screen.height * 0.05).rounded()))
    }

    /// The hint bar at the foot stands in the middle of its strip: as far from the window's edge as from a page that is cut
    /// above it (God of War's page on a TV, 24.12.2026: the screenshots ended on the bar's own edge, with 54 pt free under
    /// it). A TV's margin gives up a fifth for that; what a TV may still cut off is less (EBU R 95: 3.5 %).
    static func footEdge(_ margins: Margins, onTV: Bool) -> CGFloat { onTV ? (margins.bottom * 0.8).rounded() : margins.bottom }

    /// The top bar stands in the middle of its strip as the hint bar does in its own: as far from the window's edge as from the
    /// page below it. God of War's page on a TV, scrolled, showed the strip with 54 pt over the bar and none under it (24.12.2026).
    /// A window keeps its margin, which clears the title bar's buttons.
    static func topEdge(_ margins: Margins, onTV: Bool) -> CGFloat { onTV ? (margins.top * 0.8).rounded() : margins.top }

    /// What is free between the top bar and the page.
    static func underTopBar(_ margins: Margins, onTV: Bool) -> CGFloat { onTV ? topEdge(margins, onTV: true) : 0 }

    /// The pad's highlight, in points.
    static func ringWidth(onTV: Bool) -> CGFloat { onTV ? 5 : 3 }
}

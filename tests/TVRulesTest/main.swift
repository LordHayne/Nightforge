// Checks what changes on a TV (TVRules): tests/TVRulesTest/run.sh
import CoreGraphics
import Foundation

@main
struct TVRulesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        let full = CGSize(width: 1920, height: 1080)
        check(TVRules.margins(onTV: false, screen: full) == TVRules.normal, "not a TV: the usual margins")
        check(TVRules.margins(onTV: true, screen: full) == .init(side: 96, top: 54, bottom: 54), "1080p TV: 5 % all round")
        check(TVRules.margins(onTV: true, screen: CGSize(width: 3840, height: 2160)).side == 192, "4K points: still 5 %")
        check(TVRules.margins(onTV: true, screen: CGSize(width: 800, height: 400)) == TVRules.normal, "never less than usual")
        // Which text size counts (TextLevels): the Mac as before, a TV by itself larger, the switch steps up on both.
        check(TextLevels.scale(setting: false, onTV: false) == 1, "Mac, switch off: normal")
        check(TextLevels.scale(setting: true, onTV: false) == 1.18, "Mac, switch on: 18 % larger as before")
        check(TextLevels.scale(setting: false, onTV: true) == TextLevels.tv, "TV by itself: its own larger size")
        check(TextLevels.scale(setting: true, onTV: true) == TextLevels.tvLarger, "TV, switch on: larger still")
        check(TextLevels.tv > TextLevels.larger + 0.1, "a TV's size is clearly beyond the Mac's switch")
        check(TextLevels.tvLarger > TextLevels.tv + 0.15, "and the switch is visible on a TV")
        // The top bar: a touch larger on a TV, buttons and symbols with it; on a Mac's screen as before.
        for scale in [TextLevels.normal, TextLevels.larger] {
            check(TextLevels.bar(textScale: scale) == 1 && TextLevels.barText(textScale: scale) == scale && TextLevels.barSymbol(14, bar: 1) == 14,
                  "the bar on a Mac stays: \(scale)")
        }
        let couch = TextLevels.bar(textScale: TextLevels.tv)
        check(couch > 1 && couch < 1.2 && TextLevels.barSymbol(14, bar: couch) > 14 * couch, "a TV's bar: a touch larger, its symbols a little more")
        check(TextLevels.barText(textScale: TextLevels.tv) > TextLevels.tv && TextLevels.barText(textScale: TextLevels.tvLarger) == TextLevels.tvLarger,
              "its text too, but never past the largest")

        for onTV in [false, true] {
            check(TextLevels.scale(setting: true, onTV: onTV) > TextLevels.scale(setting: false, onTV: onTV),
                  "the switch makes it larger, TV \(onTV)")
        }
        // A dialog grows with the text but stays inside the window.
        check(TextLevels.width(520, scale: 1, window: 1920) == 520, "dialog: normal width")
        check(TextLevels.width(520, scale: 1.6, window: 1920) == 832, "dialog: grows with the text")
        check(TextLevels.width(640, scale: 1.6, window: 980) == 900, "dialog: never past the window less 40 each side")
        check(TextLevels.width(640, scale: 1.6, window: 400) == 384, "dialog: never narrower than 60 % of its width")
        check(TextLevels.width(520, scale: 1.35, window: 0) == 520 * 1.35, "no window known: by the text alone")
        let couchRoom = TVRules.margins(onTV: true, screen: full)
        check(TVRules.footEdge(TVRules.normal, onTV: false) == TVRules.normal.bottom, "a window's foot stays")
        check(TVRules.footEdge(couchRoom, onTV: true) < couchRoom.bottom && TVRules.footEdge(couchRoom, onTV: true) >= full.height * 0.035,
              "a TV's foot: lower, but inside what every TV shows")
        check(TVRules.topEdge(TVRules.normal, onTV: false) == TVRules.normal.top && TVRules.underTopBar(TVRules.normal, onTV: false) == 0,
              "a window's top bar stays")
        check(TVRules.topEdge(couchRoom, onTV: true) == TVRules.underTopBar(couchRoom, onTV: true), "a TV's top bar: in the middle of its strip")
        check(TVRules.topEdge(couchRoom, onTV: true) == TVRules.footEdge(couchRoom, onTV: true), "and as far from the edge as the hint bar")
        check(TVRules.ringWidth(onTV: true) > TVRules.ringWidth(onTV: false), "the highlight is thicker on a TV")
        print(failures == 0 ? "✓ TVRules" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

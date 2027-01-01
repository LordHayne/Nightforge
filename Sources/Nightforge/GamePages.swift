import AppKit
import SwiftUI

/// A game that opens a page in the browser by itself, as God of War did at its start on 23.12.2026: the browser took the
/// front, the curtain came up over it as for any app that pushes in, and five seconds later the game stood there waiting
/// for an answer on a page nobody had seen. Now the game comes back at once, without the curtain, and a line at the
/// bottom says that it opened a page (GamePageNote; the user's pick of 24.12.2026, board B).
struct GamePages {
    struct Look {
        /// The curtain covers the start, no picture yet.
        var curtainUp: Bool
        /// The game is ending, or Nightforge is on its way back.
        var ending = false
        var sawPicture: Bool
        /// The player went elsewhere (GameStage.left).
        var left = false
        /// The overlay is open, or another app's window stands over the game: they have the front for a reason.
        var handsOff = false
        /// A click, a ⌘, or a key of a player without a pad, just now: the browser is what they asked for.
        var playerActed = false
        /// Whether the game has sent a page to the browser (PageCatch.page); nil: it can't be known.
        var page: Bool? = nil
    }

    enum Step: Equatable { case leave, later, fetch }

    /// How often one start brings its game back from the browser: a page that keeps pushing in has a reason.
    static let limit = 3
    private(set) var fetched = 0

    /// The player goes on with the game in console mode: the browser is hidden as Nightforge hands the front on. Left there it
    /// took the front back twice while the game's window was still coming, five seconds of flicker with the desktop in
    /// between (Cat Quest on the TV, 1.1.2027). “Show page” and the Dock bring it back. At a desk it may stand beside the game.
    static func hidesBrowser(consoleMode: Bool, browserInFront: Bool) -> Bool { consoleMode && browserInFront }

    /// The way from a page back into the game (LibraryModel.backFromPage), a look every tenth of a second. A game that minimises
    /// itself behind another app, as Unity does, was still at it as it got the front: its window went while it was active, macOS
    /// gave the front to the next app, and the desktop flashed in between (Cat Quest on the TV, 1.1.2027). So its window gets
    /// the time to go first, and the curtain covers the way. A game that keeps its picture comes back without one.
    struct Return {
        enum Step: Equatable { case wait, again, done }
        /// How long its window may take to go; still there after that, it stays.
        static let looksForMinimise = 6
        /// The curtain goes once the game has stood in front with its picture this long.
        static let steadyLooks = 3
        /// In front without it this long: fetched once more.
        static let awayLooks = 8
        static let fetches = 2
        /// After that the stage's own patience has the curtain (GameStage.curtainEnds).
        static let looks = 60
        private var steady = 0, away = 0, fetched = 0

        mutating func look(gameFront: Bool, picture: Bool) -> Step {
            steady = gameFront && picture ? steady + 1 : 0
            away = gameFront ? 0 : away + 1
            if steady >= Self.steadyLooks { return .done }
            guard away >= Self.awayLooks, fetched < Self.fetches else { return .wait }
            (away, fetched) = (0, fetched + 1)
            return .again
        }
    }

    /// A browser came to the front. `later`: the curtain has the start, the line comes once it has sunk.
    mutating func browserCame(_ look: Look) -> Step {
        guard !look.ending, !look.left, !look.handsOff, !look.playerActed, look.page != false else { return .leave }
        // Under the curtain the front changes hands while a game builds its window: a page is only said if there was one.
        if look.curtainUp { return look.page == true ? .later : .leave }
        guard look.sawPicture, fetched < Self.limit else { return .leave }
        fetched += 1
        return .fetch
    }
}

/// The line at the bottom of a running game: "God of War opened a page", and with a pad the buttons that show it. Like
/// GameHint it takes nothing from the game, neither keys nor clicks. Gone by itself after eight seconds; from then on
/// the same buttons open the menu again.
@MainActor
enum GamePageNote {
    static let seconds: TimeInterval = 8
    /// The game may take no button until Epic has its answer: whoever tries them has to find the line still there.
    static let permissionSeconds: TimeInterval = 30
    private static var panel: NSPanel?
    private static var hiding: DispatchWorkItem?
    private static var until = Date.distantPast

    static var isShown: Bool { panel?.isVisible == true }

    /// `pad`: nil for a player with mouse and keyboard, who finds the page in the browser.
    /// `permission`: Epic wants the player's word for this game (PageCatch.asksPermission).
    static func show(game: String, permission: Bool = false, pad: PadSymbols?, on screen: NSScreen?) {
        guard let screen = screen ?? NSScreen.main else { return }
        let panel = self.panel ?? GameHint.make()
        self.panel = panel
        let (host, fits) = line(game: game, permission: permission, chord: pad.map { LaunchTip.chord($0.layout) })
        let size = NSSize(width: min(fits.width, screen.frame.width * 0.9), height: fits.height)
        panel.contentView = host
        panel.setFrame(NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.minY + screen.frame.height * 0.06,
                              width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        hide(after: permission ? permissionSeconds : seconds)
    }

    /// The line as the panel holds it, and its size. Measured before the view gives up its own size: asked afterwards it was
    /// 0 × 0, a panel that counted as shown and that nobody ever saw (from the first build on to 1.1.2027).
    static func line(game: String, permission: Bool, chord: String?) -> (NSView, NSSize) {
        let host = NSHostingView(rootView: GamePageLine(game: game, permission: permission, chord: chord).modifier(AccessibilityFromSettings()))
        let fits = host.fittingSize
        host.sizingOptions = []
        return (host, fits)
    }

    static func hide() {
        hiding?.cancel()
        panel?.orderOut(nil)
    }

    /// The buttons went down while it shows: it stays until they have been held long enough.
    static func holdBegan() {
        let needed = OverlayHold.seconds + 0.5
        if isShown, until.timeIntervalSinceNow < needed { hide(after: needed) }
    }

    private static func hide(after seconds: TimeInterval) {
        hiding?.cancel()
        until = Date().addingTimeInterval(seconds)
        let work = DispatchWorkItem { panel?.orderOut(nil) }
        hiding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}

struct GamePageLine: View {
    let game: String
    var permission = false
    /// "L3 + R3", nil without a pad.
    let chord: String?

    var body: some View {
        HStack(spacing: 14) {
            Text(permission ? L10n.t("%@ needs your permission at Epic once", game) : L10n.t("%@ opened a page", game))
                .font(size: 16, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .truncationMode(.middle)
            if let chord {
                HStack(spacing: 8) {
                    Text(chord)
                        .font(size: 13, weight: .bold)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.14)))
                    Text(L10n.t("Show page")).font(size: 14).foregroundStyle(Theme.muted)
                }
                .fixedSize()
            }
        }
        .lineLimit(1)
        .frame(minHeight: 24)  // as tall with the pad's buttons as without
        .padding(.leading, 20)
        .padding(.trailing, chord == nil ? 20 : 16)
        .padding(.vertical, 11)
        .background(GlassBackground(glass: .leaf, shape: Capsule()))  // the in-game menu's glass
    }
}

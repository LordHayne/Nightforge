import CoreGraphics
import Foundation

/// The mouse pointer over a game played with the pad. macOS gives no public way to hide it for
/// another app: `NSCursor.setHiddenUntilMouseMoves` and `CGDisplayHideCursor` work for the app in
/// front, a cursor rect needs the key window (`NSTrackingActiveAlways` is "not supported for
/// NSTrackingCursorUpdate"), and taking the keys for a moment makes Unity and Unreal games minimise
/// (GameStage). What's left, and touches nothing of the game's, is moving it out of the picture:
/// `CGWarpMouseCursorPosition` needs no permission and "moves … without generating events".
struct PointerParking {
    /// The mouse has to have lain still this long: whoever is using it keeps the pointer.
    static let mouseQuiet: TimeInterval = 2

    private var parkedAt: TimeInterval?
    /// The game put the pointer back into its picture while the pad was used: it steers it itself, unseen, and clicks with it.
    /// Unreal's CommonUI does (CommonAnalogCursor): the pointer lies on the entry the pad has chosen, and ✕ or A is a click
    /// there. Moved away at every press, REANIMAL's menu took ✕ only now and then (23.12.2026). So it's the game's until the next.
    private(set) var gameSteers = false

    var isParked: Bool { parkedAt != nil }

    /// Another game starts: whether it steers the pointer shows anew.
    mutating func gameStarts() {
        parkedAt = nil
        gameSteers = false
    }

    /// The bottom edge, where only the arrow's very tip is left on screen (its point is its top
    /// left); away from the corner, which may be a hot corner (bottom right is Quick Note by
    /// default), and on the screen the pointer is on, so a game on the other screen is left alone.
    static func place(on display: CGRect) -> CGPoint {
        CGPoint(x: display.maxX - 48, y: display.maxY - 1)
    }

    /// Whether the pointer is still where `place` put it (within `slack` points). A game may warp it back into its picture
    /// with no mouse event: under the curtain that is its window coming up (Wine centring it), later the game steering it (`gameSteers`).
    static func isParked(at pointer: CGPoint, on display: CGRect, slack: CGFloat = 80) -> Bool {
        let spot = place(on: display)
        return abs(pointer.x - spot.x) <= slack && pointer.y >= display.maxY - slack
    }

    /// Whether the pad's player looks at the game: a game in front of Nightforge, playing, and no curtain over it –
    /// or the curtain on its way down (`curtainGoing`: LibraryModel lowers it, then parks the pointer at once). The
    /// curtain counts as up for the 0.3 s it fades, and parking right after `lower()` never happened: the pointer the
    /// game's activation had brought back stayed in the picture until the pad was next used (23.11.2026).
    nonisolated static func overGame(gameInFront: Bool, playing: Bool, curtainUp: Bool, curtainGoing: Bool) -> Bool {
        gameInFront && playing && (curtainGoing || !curtainUp)
    }

    /// Whether to move the pointer away now. `mouseAgo`: seconds since the mouse or trackpad itself
    /// was used. Once parked it stays so until the mouse is used, then the next use of the pad
    /// parks it again. `overGame` and `question` are looked up only when it would be parked. `curtain`: at the curtain, the
    /// pad not in the game yet – there a pointer the game's window brought back goes again; after it, it's the game's.
    mutating func parksNow(padInUse: Bool, now: TimeInterval, mouseAgo: TimeInterval, pointerInUse: Bool, setting: Bool,
                           overGame: @autoclosure () -> Bool, question: @autoclosure () -> Bool,
                           curtain: Bool = false, stillParked: @autoclosure () -> Bool = true) -> Bool {
        guard !gameSteers else { return false }
        if let parkedAt, now - parkedAt > mouseAgo { self.parkedAt = nil }  // the mouse moved since
        // Brought back by the game itself, the mouse untouched.
        if parkedAt != nil, mouseAgo >= Self.mouseQuiet, !stillParked() {
            parkedAt = nil
            if !curtain {
                gameSteers = true
                return false
            }
        }
        guard setting, padInUse, parkedAt == nil, !pointerInUse, mouseAgo >= Self.mouseQuiet, overGame(), !question() else { return false }
        parkedAt = now
        return true
    }
}

import Combine
import CoreGraphics
import Foundation

/// Console mode's own pages (Thomas, 24.12.2026: it "is only the full screen and nothing more", it should be "something
/// special"): the game fills the screen, a row of covers under it, the library as shelves of large covers, everything
/// else out of the way. The rules here, without the views (ConsoleHome, ConsoleLibrary, ConsoleHeader); at the desk
/// Nightforge stays as it is.
enum ConsoleSurface {
    /// Not on the first start's pages nor over an empty library: those explain what to do, and keep their own look.
    static func shows(consoleMode: Bool, firstStart: Bool, empty: Bool) -> Bool { consoleMode && !firstStart && !empty }

    /// Covers in a row of the library.
    static let columns = 7

    /// How far a cover stands from the left edge of Home's row, in the drawing's units: the chosen one at the margin, the
    /// next ones after it, the ones before it off to the left with a sliver in sight.
    static func rowOffset(_ distance: Int) -> CGFloat {
        distance == 0 ? 0 : distance > 0 ? 228 + CGFloat(distance - 1) * 186 : CGFloat(distance) * 186
    }

    /// How much of it shows: the chosen one and the next eight whole, the ones past the screen's edge and behind faint.
    static func rowOpacity(_ distance: Int) -> Double {
        distance < 0 ? (distance == -1 ? 0.35 : 0) : distance > 8 ? 0.45 : distance == 0 ? 1 : 0.92
    }

    /// The places of Home's row that are drawn: one before, enough after to run past the screen's edge.
    static func rowPlaces(around place: Int, count: Int) -> ClosedRange<Int> {
        max(0, place - 2)...max(0, min(count - 1, place + 10))
    }

    /// The chosen cover's name stands under it, and in the last columns it runs to the left instead of off the screen.
    static func nameRunsLeft(column: Int, columns: Int = columns) -> Bool { column >= columns - 2 }

    /// Where a row of covers comes to stand: `top` points under the list's upper edge. As ScrollViewProxy takes it, a
    /// fraction that is the same on the row and on the list.
    static func anchor(top: CGFloat, row: CGFloat, list: CGFloat) -> CGFloat {
        list > row ? min(max(top / (list - row), 0), 1) : 0
    }

    /// How much of the quiet controls shows, the header's (settings, power) and the library's (store, order, filters,
    /// search): always enough to see that they are there (Thomas at the TV, 24.12.2026: nothing told how to get to Settings
    /// until the highlight was up there), whole for the mouse, once the highlight is there and while one of them is in use.
    static func tools(controller: Bool, highlightThere: Bool, inUse: Bool = false) -> Double {
        !controller || highlightThere || inUse ? 1 : 0.5
    }

    /// The search field beside the shelves and chips: as wide as it likes, narrower where they leave less, and nil (gone,
    /// the button for it stays) rather than pushing the page aside.
    static func searchWidth(page: CGFloat, shelves: CGFloat, chips: CGFloat, gap: CGFloat, wanted: CGFloat) -> CGFloat? {
        let left = page - shelves - gap - (chips > 0 ? chips + gap / 2 : 0)
        return left >= 180 ? min(left, wanted) : nil
    }

    /// The one line under the game's name on Home: the first of these that is so.
    enum Line: CaseIterable, Equatable {
        case starting, running, unplugged, noSpace, lowPower, charger, hot, battery, standing
    }

    static func line(_ holds: (Line) -> Bool) -> Line { Line.allCases.first { $0 == .standing || holds($0) } ?? .standing }

    /// The controls of a game page's first screen (ConsoleGamePage): the pad's highlight on one brings the whole screen back.
    static func onFirstScreen(_ id: String) -> Bool {
        ["play", "detail.options", "detail.more", "detail.tryAnyway", "detail.fullGame", "detail.newestEngine", "detail.redownload"].contains(id)
            || id.hasPrefix("detail.shot.")
    }
}

/// The drawing's measures (1920 × 1080) on the screen at hand: a 4K TV at full resolution takes twice as much, a
/// MacBook's screen less. `text` adds the step of "Larger text"; the drawing's own sizes are made for the couch.
struct ConsoleMetrics: Equatable {
    let size: CGSize
    let unit: CGFloat
    let text: CGFloat

    init(size: CGSize, larger: Bool = false) {
        self.size = size
        unit = max(0.5, min(size.width / 1920, size.height / 1080))
        text = larger ? unit * 1.18 : unit
    }

    /// For a page both sides share ("Discover") at the desk: the same drawing in the window, its text by the player's text size.
    init(desk size: CGSize, textScale: CGFloat) {
        self.size = size
        unit = max(0.6, min(size.width / 1920, size.height / 1080))
        text = unit * textScale
    }

    /// The drawing's `value` in points here.
    func callAsFunction(_ value: CGFloat) -> CGFloat { value * unit }

    /// A text's size.
    func type(_ value: CGFloat) -> CGFloat { value * text }

    /// The margin left and right.
    var side: CGFloat { 100 * unit }
    /// The header's and the hints' strips.
    var header: CGFloat { 110 * unit }
    var foot: CGFloat { 100 * unit }

    /// Where the header's N stands, in the window: the opening's N lands on it.
    var mark: CGRect { CGRect(x: 104 * unit, y: 46 * unit, width: 36 * unit, height: 48 * unit) }
}

/// The library's shelves in console mode, side by side over the covers; L2 and R2 change them.
enum ConsoleShelf: CaseIterable, Equatable {
    case installed, all, later

    /// Which ones there are: an empty shelf isn't offered, "all games" always is.
    static func offered(installed: Int, later: Int) -> [ConsoleShelf] {
        (installed > 0 ? [.installed] : []) + [.all] + (later > 0 ? [.later] : [])
    }

    /// The one that shows: the player's, while it's there – else every game.
    static func shown(_ wanted: ConsoleShelf, offered: [ConsoleShelf]) -> ConsoleShelf { offered.contains(wanted) ? wanted : .all }

    /// One to the left or right; nil at either end.
    static func step(_ delta: Int, from shelf: ConsoleShelf, offered: [ConsoleShelf]) -> ConsoleShelf? {
        guard let place = offered.firstIndex(of: shelf), offered.indices.contains(place + delta) else { return nil }
        return offered[place + delta]
    }
}

/// The row's end was reached on Home: it gives a little and comes back (ConsoleGive).
@MainActor
final class ConsoleEdge: ObservableObject {
    static let shared = ConsoleEdge()
    /// How often, and which way last: 1 past the right end, -1 past the left one.
    @Published private(set) var pushes = 0
    private(set) var way = 0

    func push(_ way: Int) {
        self.way = way
        pushes += 1
    }
}

/// How the opening runs, in seconds (variant A, Thomas' choice of 24.12.2026: the light draws through the picture, the N
/// comes out of it and goes to its place in the header, the page appears around it).
enum ConsoleOpeningPlan {
    struct Span: Equatable {
        let from: TimeInterval, to: TimeInterval
        var length: TimeInterval { to - from }
    }

    // The first part: the light comes in from the left along the seam's line, the seam lights up, the metal follows.
    static let beam = Span(from: 0.15, to: 1.05)
    static let seam = Span(from: 0.55, to: 0.95)
    static let metal = Span(from: 0.62, to: 1.2)
    /// The N stands from here on; at Nightforge's own start it waits for the library.
    static let stands: TimeInterval = 1.35

    // The second part, counted from when the N leaves.
    static let journey = Span(from: 0, to: 0.62)
    static let seamOut = Span(from: 0.55, to: 0.75)
    static let metalOut = Span(from: 0.6, to: 0.72)
    static let nightOut = Span(from: 0.05, to: 0.75)
    /// When the header's own N is there, under the one that lands.
    static let markIn = Span(from: 0.5, to: 0.6)
    static let end: TimeInterval = 1.15

    // "Mac to sleep", the same way back: the night comes over the page, the light leaves the seam for where it came from,
    // the N goes dark, then black.
    static let closeNight = Span(from: 0, to: 0.4)
    static let closeMark = Span(from: 0.1, to: 0.45)
    static let closeBeam = Span(from: 0.45, to: 1.05)
    static let closeSeam = Span(from: 0.45, to: 0.7)
    static let closeMetal = Span(from: 0.6, to: 1)
    static let closeBlack = Span(from: 0.75, to: 1.15)
    /// Black from here on: the Mac is told to sleep.
    static let closed: TimeInterval = 1.25
    /// The black stays this long, so the page doesn't come back before the Mac is asleep; it wakes to the page.
    static let asleep: TimeInterval = 4
    /// A press calls the sleep off – not the one that chose it, still held.
    static let closeHolds: TimeInterval = 0.45

    /// With "Reduce motion": the N fades in, stands and fades out with the night.
    static let stillIn: TimeInterval = 0.35
    static let stillStands: TimeInterval = 0.8
    static let stillOut: TimeInterval = 0.4

    /// The longest the N waits for a library that is still being read.
    static let longestWait: TimeInterval = 6
    /// A press that ends the opening does nothing else: what's pressed within this still belongs to it.
    static let pressBelongs: TimeInterval = 0.35

    /// Not over a game or its start, not over the first start's pages, and not where the window isn't on screen.
    static func plays(turnedOn: Bool, atStart: Bool, firstStart: Bool, gameOn: Bool, starting: Bool, windowThere: Bool) -> Bool {
        (turnedOn || atStart) && !firstStart && !gameOn && !starting && windowThere
    }

    /// Whether the light still waits in the dark: it set out on the Mac's screen while the TV was changing, and nobody at the
    /// TV saw it (Thomas, 24.12.2026). `tvBusy`: the screen's picture may not be there yet (SteadyPlan) – a receiver was away
    /// for 43 seconds that day, and then still had to find its picture. Any press ends the wait.
    static func waits(for seconds: TimeInterval, ready: Bool, tvBusy: Bool) -> Bool { !ready && seconds < (tvBusy ? 80 : 5) }

    /// Whether the N leaves for its place now: it has stood, and the library is there (or took too long).
    static func leaves(after seconds: TimeInterval, libraryThere: Bool) -> Bool {
        seconds >= stands && (libraryThere || seconds >= longestWait)
    }
}

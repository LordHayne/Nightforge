import AppKit
import QuartzCore
import SwiftUI

/// Controller focus for everything besides the game list: buttons, switches and pickers in every
/// window (game options, settings, setup, the top bar) mark themselves with `.padFocus`, and the
/// pad moves a highlight between them by where they sit on screen – so a control added later
/// works with the pad without any wiring. The highlight only shows once the pad moved it.
@MainActor
final class PadFocus: ObservableObject {
    static let shared = PadFocus()

    struct Item {
        weak var view: NSView?
        var enabled: Bool
        var activate: () -> Void
        /// False for one that is only read (a line with a hint, a block of the report): the bar names no A there.
        var presses = true
        /// Left/right on a switch or picker change its value instead of moving on.
        var adjust: ((Int) -> Void)?
        /// Where the highlight starts in its window: a dialog's default answer, like Return.
        var preferred = false
        /// The part of the window it belongs to (`padZone`); nil for the rest.
        var zone: PadZone?
    }

    @Published private(set) var focused: String? { didSet { leaving = nil } }
    /// The highlighted control that just left its window (`unregister`); nil again as soon as the highlight goes anywhere.
    private var leaving: String?
    /// The control the highlight just went to, while it still scrolls into sight.
    private var arriving: (id: String, until: Date)?
    /// What scrolls is on its way to the next control: a stick held down waits for it.
    private var scrollingOn = false
    private var items: [String: Item] = [:]

    func register(_ id: String, _ item: Item) {
        let before = items[id]?.enabled
        items[id] = item
        // The button just pressed may have nothing left to do (Settings' "Clear"): the bar drops its A. A moment later, as below.
        guard id == focused, let before, before != item.enabled else { return }
        DispatchQueue.main.async { [weak self] in self?.objectWillChange.send() }
    }

    /// Only when `view` still holds the id: a control rebuilt under the same id keeps its place. The highlight itself goes a
    /// moment later: SwiftUI calls this while it takes a window's views down, and a change published in the middle of that
    /// reaches views of the same window. On macOS 26 Swift ends the app for it ("Simultaneous accesses", seen on GitHub's Mac
    /// on 28.12.2026; macOS 27 let it pass).
    func unregister(_ id: String, view: NSView) {
        guard items[id]?.view === view || items[id]?.view == nil else { return }
        items[id] = nil
        guard focused == id else { return }
        leaving = id
        DispatchQueue.main.async { [weak self] in
            guard let self, leaving == id, items[id] == nil else { return }
            focused = nil
        }
    }

    /// The usable controls in sight in `window`, with their frames in window coordinates (y up) – only
    /// those in `zone` when one is given.
    private func entries(in window: NSWindow, zone: PadZone? = nil, enabled: Bool = true) -> [(id: String, item: Item, frame: CGRect)] {
        items.compactMap { id, item in
            guard item.enabled == enabled, zone == nil || item.zone == zone, let view = item.view, view.window === window,
                  !view.isHiddenOrHasHiddenAncestor, view.visibleRect.width > 0 else { return nil }
            return (id, item, view.convert(view.bounds, to: nil))
        }
    }

    /// Where each usable control sits in `window`, by id, in window coordinates (y up): what a layout test measures.
    func frames(in window: NSWindow) -> [String: CGRect] {
        Dictionary(uniqueKeysWithValues: entries(in: window).map { ($0.id, $0.frame) })
    }

    func hasItems(in window: NSWindow, zone: PadZone? = nil) -> Bool { !entries(in: window, zone: zone).isEmpty }

    /// The zone of the highlighted control when it's in `window`.
    func focusedZone(in window: NSWindow) -> PadZone? {
        guard let focused else { return nil }
        return entries(in: window).first { $0.id == focused }?.item.zone
    }

    /// The focused control when it's in `window`.
    func focusedItem(in window: NSWindow) -> Item? {
        guard let focused else { return nil }
        return entries(in: window).first { $0.id == focused }?.item
    }

    /// Whether the highlight stands on a control of `window` the pad reaches. `focused` alone doesn't say so: a dialog that
    /// closed by itself left its id there, and the bar named a B that did nothing (Thomas at the TV, 24.12.2026).
    func stands(in window: NSWindow?) -> Bool { window.map { focusedItem(in: $0) != nil } ?? false }

    /// Whether A does something where the highlight is, in whichever window: not on a control with nothing to do any more,
    /// nor on one that is only read.
    var canPress: Bool { focused.flatMap { items[$0] }.map { $0.enabled && $0.presses } ?? false }

    /// Drops a highlight whose control has left its window. One only scrolled out of sight keeps it.
    func dropLost() {
        guard let focused, arriving.map({ $0.id == focused && Date() < $0.until }) != true, items[focused]?.view?.window == nil else { return }
        self.focused = nil
    }

    func clear() { focused = nil }

    /// Puts the highlight on a control, as when a list closes and it goes back to its chip.
    func focus(_ id: String) { focused = id }

    /// The highlight where the pad would start in `window` (its preferred control, else the first), with no press yet:
    /// console mode's at-once highlight (ConsoleMode.focusPlace). Nothing where one stands in it already.
    func placeAtOnce(in window: NSWindow, within zone: PadZone? = nil) {
        // One in the zone asked for (an open panel) counts; one on the level behind it doesn't.
        guard focusedItem(in: window).map({ zone == nil || $0.zone == zone }) != true else { return }
        move(dx: 0, dy: 0, in: window, within: zone)
    }

    /// Brings the highlighted control into view where a scroll view hides it, with room around it
    /// (`top` more where a bar covers the top, like a game page's) – smoothly, as the trackpad
    /// would, not with a jump.
    func reveal(_ id: String?, top: CGFloat = 48, bottom: CGFloat = 48) {
        guard let id, let view = items[id]?.view else { return }
        guard let scroll = PageScroll.around(view) ?? PageScroll(view.enclosingScrollView) else {
            view.scrollToVisible(view.bounds.insetBy(dx: 0, dy: -48))
            return
        }
        scroll.show(view.convert(view.bounds, to: scroll.clip), top: top, bottom: bottom)
    }

    /// Down (or up) a page past its first or last control, `fraction` of what shows at a time, or
    /// false at its end. The pad on a game's page reaches what has no control of its own (the
    /// description, the cards under the screenshots).
    @discardableResult
    func page(down: Bool, in window: NSWindow, fraction: CGFloat = 0.45) -> Bool {
        guard let scroll = pageScroll(in: window) else { return false }
        return scroll.move(by: (down ? 1 : -1) * scroll.visibleHeight * fraction, animated: true)
    }

    /// All the way down (or up) a page, smoothly: L2/R2 on a game's page.
    func pageEnd(down: Bool, in window: NSWindow) {
        pageScroll(in: window)?.move(by: down ? 1_000_000 : -1_000_000, animated: true)
    }

    /// Scrolls `points` down (negative: up) at once – the right stick, frame by frame.
    @discardableResult
    func scroll(by points: CGFloat, in window: NSWindow) -> Bool {
        pageScroll(in: window)?.move(by: points, animated: false) ?? false
    }

    /// What the pad scrolls in `window`: the scroll view around the highlighted control, else the
    /// biggest one that has more than it shows (a game's page, the library's grid, Settings).
    private func pageScroll(in window: NSWindow) -> PageScroll? {
        if let focused, let view = items[focused]?.view, view.window === window, let scroll = PageScroll(view.enclosingScrollView), scroll.canScroll {
            return scroll
        }
        var found: [NSScrollView] = []
        func walk(_ view: NSView) {
            if let scroll = view as? NSScrollView, !scroll.isHiddenOrHasHiddenAncestor { found.append(scroll) }
            view.subviews.forEach(walk)
        }
        if let content = window.contentView { walk(content) }
        return found.compactMap(PageScroll.init).filter(\.canScroll)
            .max { $0.clip.bounds.width * $0.clip.bounds.height < $1.clip.bounds.width * $1.clip.bounds.height }
    }

    /// Moves the highlight one step (dx: -1 left, 1 right; dy: -1 up, 1 down). With nothing
    /// focused yet, it starts on the preferred control (a dialog's default answer); else up enters
    /// from the bottom (the main window's action row, above the games) and any other direction
    /// from the top. Returns false when there's nothing that way.
    /// `zone`: only between the controls there (an open panel), entering it when the highlight is elsewhere.
    /// Up and down, a list or page that scrolls follows the highlight (`follow`), everywhere but where the caller hands on
    /// to the games itself (`follows: false`: Home, the library's chips above the covers).
    /// `rows`: each row of such a page in turn (`nextRow`). Not a game's page, whose card beside the buttons isn't between them
    /// and the page's first button: up from Play it went there, and down again never came back to Play (31.12.2026).
    @discardableResult
    func move(dx: Int, dy: Int, in window: NSWindow, within zone: PadZone? = nil, follows: Bool = true, rows: Bool = true) -> Bool {
        let all = entries(in: window, zone: zone)
        guard !all.isEmpty else { return false }
        // One that has nothing to do any more keeps its place: on from there, not from the top again (30.12.2026, after "Clear").
        guard let current = all.first(where: { $0.id == focused })
                ?? entries(in: window, zone: zone, enabled: false).first(where: { $0.id == focused }) else {
            if let preferred = all.first(where: { $0.item.preferred }) {
                focused = preferred.id
                return true
            }
            let sorted = all.sorted { a, b in
                abs(a.frame.midY - b.frame.midY) > 8 ? a.frame.midY > b.frame.midY : a.frame.minX < b.frame.minX
            }
            // Bottom row when coming up from below: its leftmost control (the play button).
            let start = dy < 0 ? sorted.filter { abs($0.frame.midY - sorted.last!.frame.midY) < 8 }.min { $0.frame.minX < $1.frame.minX }
                               : sorted.first
            focused = start?.id
            return start != nil
        }
        if dx != 0, current.item.enabled, let adjust = current.item.adjust {
            adjust(dx)
            return true
        }
        if follows, let moved = follow(current, dy: dy, in: window, zone: zone, rows: rows) { return moved }
        guard let best = nearest(from: current, among: all, dx: dx, dy: dy) else { return false }
        focused = follows && rows && dy != 0 ? rowByRow(from: current, among: all, dy: dy) ?? best : best
        return true
    }

    /// Up or down on a page too short to scroll (Settings' first tab), or into one from outside it (its tabs): the next row
    /// there, as `near` has it on a longer one. nil: nothing further that way on either page.
    private func rowByRow(from current: (id: String, item: Item, frame: CGRect), among all: [(id: String, item: Item, frame: CGRect)], dy: Int) -> String? {
        /// The outermost: a row that only runs sideways lies in the page's own.
        func page(_ view: NSView?) -> NSView? {
            var scroll = view?.enclosingScrollView
            while let outer = scroll?.enclosingScrollView { scroll = outer }
            return scroll?.documentView
        }
        let best = nearest(from: current, among: all, dx: 0, dy: dy)
        for page in [page(current.item.view), page(best.flatMap { items[$0]?.view })].compactMap({ $0 }) {
            let row = nextRow(from: current.frame, among: all.filter { $0.id != current.id && $0.item.view?.isDescendant(of: page) == true }, dy: dy)
            if let next = nearest(from: current, among: row, dx: 0, dy: dy) { return next }
        }
        return nil
    }

    /// Up or down in a list or page that scrolls: the highlight goes on to the next control in it, in sight or not, and
    /// what scrolls follows. Where the next one is far off or isn't there yet (a long text, a form's rows, which are built
    /// as they come into sight), it scrolls on, and the highlight goes to what that brought. nil: nothing more in there that
    /// way, or the control is in nothing that scrolls.
    private func follow(_ current: (id: String, item: Item, frame: CGRect), dy: Int, in window: NSWindow, zone: PadZone?, rows: Bool) -> Bool? {
        guard dy != 0, let list = current.item.view.flatMap(PageScroll.around) else { return nil }
        if scrollingOn { return true }
        // Scrolled out of sight with the right stick, and the step goes its way: it comes back first.
        let shows = list.clip.convert(list.clip.bounds, to: nil)
        if arriving.map({ $0.id == current.id && Date() < $0.until }) != true,
           dy < 0 ? current.frame.minY >= shows.maxY : current.frame.maxY <= shows.minY {
            arrive(current.id)
            return true
        }
        let next = near(current, dy: dy, in: list, of: window, zone: zone, rows: rows)
        if PadRules.scrollsFirst(dy: dy, moreThatWay: list.hasMore(down: dy > 0), targetInList: next != nil) {
            list.move(by: CGFloat(dy) * list.visibleHeight * 0.45, animated: true)
            scrollingOn = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
                guard let self else { return }
                scrollingOn = false
                guard focused == current.id, let view = items[current.id]?.view, view.window === window else { return }
                let now = (id: current.id, item: current.item, frame: view.convert(view.bounds, to: nil))
                if let next = near(now, dy: dy, in: list, of: window, zone: zone, rows: rows) { arrive(next) }
            }
            return true
        }
        guard let next else { return nil }
        arrive(next)
        return true
    }

    private func arrive(_ id: String) {
        focused = id
        arriving = (id, Date().addingTimeInterval(0.5))
        reveal(id)
    }

    /// The next control that way in what scrolls: in sight, or no more than about half a view further.
    private func near(_ current: (id: String, item: Item, frame: CGRect), dy: Int, in list: PageScroll, of window: NSWindow, zone: PadZone?, rows: Bool) -> String? {
        let inside = items.compactMap { id, item -> (id: String, item: Item, frame: CGRect)? in
            guard item.enabled, zone == nil || item.zone == zone, let view = item.view, view.window === window, view.bounds.width > 0,
                  !view.isHiddenOrHasHiddenAncestor, view.isDescendant(of: list.document) else { return nil }
            return (id, item, view.convert(view.bounds, to: nil))
        }
        let row = rows ? nextRow(from: current.frame, among: inside.filter { $0.id != current.id }, dy: dy) : []
        guard let next = nearest(from: current, among: row.isEmpty ? inside : row, dx: 0, dy: dy).flatMap({ id in inside.first { $0.id == id } }) else { return nil }
        let gap = abs(next.frame.midY - current.frame.midY) - (next.frame.height + current.frame.height) / 2
        // Not visibleRect: a view that doesn't clip reports the window's part there, wherever it lies itself.
        let inSight = list.clip.convert(list.clip.bounds, to: nil).intersects(next.frame)
        return inSight || gap < list.visibleHeight * 0.6 ? next.id : nil
    }

    /// The controls of the next row that way, in a list that scrolls: each row in turn. By distance alone the narrow button at
    /// a row's right edge lost to the wide row behind it, and the pad never reached Settings' "Clear" for the shader caches
    /// from either side (30.12.2026).
    private func nextRow(from frame: CGRect, among all: [(id: String, item: Item, frame: CGRect)], dy: Int) -> [(id: String, item: Item, frame: CGRect)] {
        func along(_ other: CGRect) -> CGFloat { (frame.midY - other.midY) * CGFloat(dy) }  // window y grows upward
        let beyond = all.filter { along($0.frame) > 4 && !PadRules.sameRow($0.frame, frame) }
        guard let first = beyond.min(by: { along($0.frame) < along($1.frame) }) else { return [] }
        return beyond.filter { PadRules.sameRow($0.frame, first.frame) }
    }

    /// The nearest control from `current` in that direction; straying sideways costs more than distance. Left and right stay in
    /// their own row while it goes on, however far its next control is, and never lead into the top bar or out of it: in the
    /// library on the TV, right from "All games" went up to "Library" and from there on, before the chips at the row's other
    /// end (the user, 1.1.2027). Up is up.
    private func nearest(from current: (id: String, item: Item, frame: CGRect), among all: [(id: String, item: Item, frame: CGRect)],
                         dx: Int, dy: Int) -> String? {
        let from = current.frame
        var others = all.filter { $0.id != current.id }
        if dx != 0 {
            let row = others.filter { PadRules.sameRow($0.frame, from) && ($0.frame.midX - from.midX) * CGFloat(dx) > 4 }
            others = row.isEmpty ? others.filter { ($0.item.zone == .top) == (current.item.zone == .top) } : row
        }
        let best = others.compactMap { other -> (String, CGFloat)? in
            let along: CGFloat, across: CGFloat
            if dx != 0 {
                along = (other.frame.midX - from.midX) * CGFloat(dx)
                across = abs(other.frame.midY - from.midY)
            } else {
                along = (from.midY - other.frame.midY) * CGFloat(dy)  // window y grows upward
                across = abs(other.frame.midX - from.midX)
            }
            // Sideways stays in the row (within 45°); up and down may reach across to the next one.
            guard along > 4, dx == 0 || across < along else { return nil }
            return (other.id, along + across * 2)
        }.min { $0.1 < $1.1 }
        return best?.0
    }
}

/// A part of a window the pad moves within: an open panel keeps the highlight to itself.
/// `top` and `game` are Home's top bar and the selected game's buttons (PadRules.homeEntry); `extra` is the card
/// beside them (Epic's free game), reached sideways from the buttons (PadRules.homeSideways).
enum PadZone: Equatable { case panel, top, game, extra }

private struct PadReachableKey: EnvironmentKey { static let defaultValue = true }
private struct PadZoneKey: EnvironmentKey { static let defaultValue: PadZone? = nil }

extension EnvironmentValues {
    fileprivate var padReachable: Bool {
        get { self[PadReachableKey.self] }
        set { self[PadReachableKey.self] = newValue }
    }
    fileprivate var padZone: PadZone? {
        get { self[PadZoneKey.self] }
        set { self[PadZoneKey.self] = newValue }
    }
}

extension View {
    /// Takes the controls in here off the pad's map while `reachable` is false: a level kept out of
    /// sight behind another (the library behind a game's page). Opacity alone doesn't hide them from AppKit.
    func padReachable(_ reachable: Bool) -> some View { environment(\.padReachable, reachable) }

    /// The controls in here belong to `zone`.
    func padZone(_ zone: PadZone) -> some View { environment(\.padZone, zone) }

    /// Makes a control reachable with the pad. `activate` is what A does on it, nil for one that is only read; `adjust`, for
    /// switches and pickers, what left/right do. `shape` is the highlight's corner radius;
    /// `preferred` marks a dialog's default answer, where the highlight starts. `ring: false` for a
    /// control that draws the highlight itself (a launcher card).
    func padFocus(_ id: String, enabled: Bool = true, cornerRadius: CGFloat = 10, preferred: Bool = false, ring: Bool = true,
                  activate: (() -> Void)?, adjust: ((Int) -> Void)? = nil) -> some View {
        modifier(PadFocusModifier(id: id, enabled: enabled, cornerRadius: cornerRadius, preferred: preferred, ring: ring,
                                  activate: activate, adjust: adjust))
    }

    /// A switch: A and left/right flip it.
    func padFocus(_ id: String, enabled: Bool = true, toggle: Binding<Bool>) -> some View {
        padFocus(id, enabled: enabled, activate: { toggle.wrappedValue.toggle() },
                 adjust: { _ in toggle.wrappedValue.toggle() })
    }

    /// A picker: left/right step through `values`, A steps forward and wraps around.
    func padFocus<Value: Equatable>(_ id: String, enabled: Bool = true, selection: Binding<Value>, values: [Value]) -> some View {
        func step(_ delta: Int, wrap: Bool) {
            guard !values.isEmpty else { return }
            let index = values.firstIndex(of: selection.wrappedValue) ?? 0
            let next = wrap ? (index + delta + values.count) % values.count : min(max(index + delta, 0), values.count - 1)
            selection.wrappedValue = values[next]
        }
        return padFocus(id, enabled: enabled, activate: { step(1, wrap: true) }, adjust: { step($0, wrap: false) })
    }
}

private struct PadFocusModifier: ViewModifier {
    let id: String
    let enabled: Bool
    let cornerRadius: CGFloat
    let preferred: Bool
    let ring: Bool
    let activate: (() -> Void)?
    let adjust: ((Int) -> Void)?
    @ObservedObject private var focus = PadFocus.shared
    @Environment(\.padReachable) private var reachable
    @Environment(\.padZone) private var zone

    func body(content: Content) -> some View {
        content
            .background(PadAnchor(id: id, enabled: enabled && reachable, preferred: preferred, zone: zone,
                                  activate: activate, adjust: adjust))
            .overlay {
                if ring && focus.focused == id {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Theme.sodium, lineWidth: Theme.focusRing)
                        .padding(-(Theme.focusRing + 2))
                        .shadow(color: Theme.sodium.opacity(0.5), radius: 8)
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.12), value: focus.focused == id)
    }
}

/// Puts the control on the map: its NSView tells PadFocus the window and where it sits, and every
/// SwiftUI update hands over fresh actions (they capture the view's current state).
private struct PadAnchor: NSViewRepresentable {
    let id: String
    let enabled: Bool
    let preferred: Bool
    let zone: PadZone?
    let activate: (() -> Void)?
    let adjust: ((Int) -> Void)?

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        view.identifier = NSUserInterfaceItemIdentifier(id)
        PadFocus.shared.register(id, .init(view: view, enabled: enabled, activate: activate ?? {}, presses: activate != nil, adjust: adjust,
                                           preferred: preferred, zone: zone))
    }

    static func dismantleNSView(_ view: NSView, coordinator: ()) {
        MainActor.assumeIsolated {
            if let id = view.identifier?.rawValue { PadFocus.shared.unregister(id, view: view) }
        }
    }
}

/// A vertical scroll view as the pad moves it: in "down" and "up", whichever way its content is
/// flipped, never past either end.
@MainActor
struct PageScroll {
    let scroll: NSScrollView
    let clip: NSClipView
    let document: NSView

    init?(_ scroll: NSScrollView?) {
        guard let scroll, let document = scroll.documentView else { return nil }
        self.scroll = scroll
        self.clip = scroll.contentView
        self.document = document
    }

    /// The nearest one around `view` that has more than it shows, past a row that only runs sideways.
    static func around(_ view: NSView) -> PageScroll? {
        var next = view.enclosingScrollView
        while let scroll = next {
            if let page = PageScroll(scroll), page.canScroll { return page }
            next = scroll.enclosingScrollView
        }
        return nil
    }

    var visibleHeight: CGFloat { clip.bounds.height }
    private var range: CGFloat { max(0, document.frame.height - clip.bounds.height) }
    var canScroll: Bool { range > 1 }

    /// How far down it is, 0 at the top.
    private var down: CGFloat {
        clip.isFlipped ? clip.bounds.origin.y : range - clip.bounds.origin.y
    }

    private func origin(down: CGFloat) -> NSPoint {
        let clamped = min(max(down, 0), range)
        return NSPoint(x: clip.bounds.origin.x, y: clip.isFlipped ? clamped : range - clamped)
    }

    /// Whether there is more to see that way.
    func hasMore(down: Bool) -> Bool { down ? self.down < range - 0.5 : self.down > 0.5 }

    /// False when it's at that end already.
    @discardableResult
    func move(by points: CGFloat, animated: Bool) -> Bool {
        let target = min(max(down + points, 0), range)
        guard abs(target - down) > 0.5 else { return false }
        set(origin(down: target), animated: animated)
        return true
    }

    /// Scrolls just enough that `rect` (in the clip view's coordinates) shows, with room above and below.
    func show(_ rect: NSRect, top: CGFloat, bottom: CGFloat) {
        let height = clip.bounds.height
        // Distance from the content's top to the rect's top and bottom edge.
        let rectTop = clip.isFlipped ? rect.minY : document.frame.height - rect.maxY
        let rectBottom = rectTop + rect.height
        var target = down
        if rectTop - top < down {
            target = rectTop - top
        } else if rectBottom + bottom > down + height {
            target = min(rectBottom + bottom - height, rectTop - top)
        }
        guard abs(target - down) > 0.5 else { return }
        set(origin(down: target), animated: true)
    }

    private func set(_ origin: NSPoint, animated: Bool) {
        let still = Prefs.reduceMotion(system: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                                       stored: UserDefaults.standard.string(forKey: Prefs.Keys.reduceMotion) ?? "")
        if animated && !still {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.28
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                clip.animator().setBoundsOrigin(origin)
            } completionHandler: { [scroll, clip] in
                MainActor.assumeIsolated { scroll.reflectScrolledClipView(clip) }
            }
        } else {
            clip.setBoundsOrigin(origin)
            scroll.reflectScrolledClipView(clip)
        }
    }
}

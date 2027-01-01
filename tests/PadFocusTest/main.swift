// Checks PadFocus: entering, moving by position, adjusting, and staying in its own window:
// tests/PadFocusTest/run.sh
import AppKit
import Combine
import SwiftUI

@main
struct PadFocusTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    @MainActor
    static func main() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        let other = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        let focus = PadFocus.shared
        var pressed: [String] = []
        var value = 0
        var views: [NSView] = []

        // Window y grows upward: a top row (y 300) with two buttons, a picker in the middle,
        // and a bottom row (y 40) with play and options.
        func add(_ id: String, _ frame: NSRect, in window: NSWindow = window, enabled: Bool = true, adjust: ((Int) -> Void)? = nil) {
            let view = NSView(frame: frame)
            window.contentView!.addSubview(view)
            views.append(view)
            focus.register(id, .init(view: view, enabled: enabled, activate: { pressed.append(id) }, adjust: adjust))
        }
        add("top.left", NSRect(x: 40, y: 300, width: 80, height: 30))
        add("top.right", NSRect(x: 460, y: 300, width: 80, height: 30))
        add("picker", NSRect(x: 40, y: 170, width: 200, height: 30), adjust: { value += $0 })
        add("play", NSRect(x: 40, y: 40, width: 160, height: 50))
        add("options", NSRect(x: 230, y: 40, width: 50, height: 50))
        add("disabled", NSRect(x: 320, y: 40, width: 50, height: 50), enabled: false)
        add("elsewhere", NSRect(x: 40, y: 40, width: 50, height: 50), in: other)

        check(focus.move(dx: 0, dy: -1, in: window) && focus.focused == "play", "up from below enters at the bottom left: \(focus.focused ?? "nil")")
        focus.move(dx: 1, dy: 0, in: window)
        check(focus.focused == "options", "right moves along the row: \(focus.focused ?? "nil")")
        check(!focus.move(dx: 1, dy: 0, in: window) && focus.focused == "options", "disabled controls are skipped, nothing further right")
        focus.move(dx: 0, dy: -1, in: window)
        check(focus.focused == "picker", "up reaches the picker: \(focus.focused ?? "nil")")
        focus.move(dx: 1, dy: 0, in: window)
        focus.move(dx: 1, dy: 0, in: window)
        focus.move(dx: -1, dy: 0, in: window)
        check(value == 1 && focus.focused == "picker", "left/right on a picker change its value")
        focus.move(dx: 0, dy: -1, in: window)
        check(focus.focused == "top.left", "up goes to the nearest control above, not the far one: \(focus.focused ?? "nil")")
        focus.focusedItem(in: window)?.activate()
        check(pressed == ["top.left"], "A presses the highlighted control")
        check(focus.focusedItem(in: other) == nil, "focus in one window isn't focus in another")
        focus.clear()
        check(focus.move(dx: 0, dy: 1, in: window) && focus.focused == "top.left", "any other way enters at the top left")
        // The highlight's id left behind by a control that is gone (24.12.2026: the bar named a B that did nothing).
        focus.focus("dialog.gone")
        check(focus.focused != nil && !focus.stands(in: window), "an id with no control: the highlight stands nowhere")
        focus.dropLost()
        check(focus.focused == nil, "… and is dropped")
        focus.focus("top.left")
        focus.dropLost()
        check(focus.stands(in: window) && !focus.stands(in: other) && !focus.stands(in: nil), "one in its window stays, and stands only there")
        // The button just pressed has nothing left to do (30.12.2026, Settings' "Clear"): the bar must drop its A, and the next
        // step goes on from there instead of starting at the top.
        focus.focus("play")
        check(focus.canPress, "A does something on a button")
        var heard = 0
        let ear = focus.objectWillChange.sink { heard += 1 }
        focus.register("play", .init(view: views[3], enabled: false, activate: {}))
        check(heard == 0 && !focus.canPress, "… not once it's off, and nothing is told in the middle of an update")
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        check(heard == 1, "… the bar hears of it a moment later: \(heard)")
        ear.cancel()
        focus.move(dx: 1, dy: 0, in: window)
        check(focus.focused == "options", "on from the button that went off: \(focus.focused ?? "nil")")
        focus.register("play", .init(view: views[3], enabled: true, activate: { pressed.append("play") }))
        // Lines that are only read (the report's text, Settings' "No account"): the highlight goes there, the bar names no A.
        focus.focus("play")
        focus.register("play", .init(view: views[3], enabled: true, activate: {}, presses: false))
        check(focus.stands(in: window) && !focus.canPress, "a line that is only read takes the highlight, and A isn't named")
        focus.register("play", .init(view: views[3], enabled: true, activate: { pressed.append("play") }))
        focus.focus("top.left")
        // SwiftUI takes a window's views down and calls this in the middle of it: nothing may be published in there, or macOS 26
        // ends the app (GitHub's run of 28.12.2026).
        var told = 0
        let listener = focus.objectWillChange.sink { told += 1 }
        focus.unregister("top.left", view: views[0])
        check(told == 0 && focus.focusedItem(in: window) == nil && !focus.stands(in: window), "a control that goes away: nothing is told yet, the highlight stands nowhere")
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        check(focus.focused == nil && told == 1, "… and a moment later it takes the highlight with it")
        // Put somewhere meanwhile, on a control that is still to come too: it stays there.
        focus.focus("options")
        focus.unregister("options", view: views.first { focus.focusedItem(in: window)?.view === $0 }!)
        focus.focus("to.come")
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        check(focus.focused == "to.come", "the highlight already put elsewhere stays: \(focus.focused ?? "nil")")
        listener.cancel()
        focus.clear()

        // Console mode's library on a TV: the bar with its pages over the shelves, the chips at the other end of the shelves' row.
        // Right goes along the row to its end and never up into the bar (the user, 1.1.2027); up does.
        let library = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1_920, height: 1_080), styleMask: [.borderless], backing: .buffered, defer: false)
        for (id, x, y, width, zone) in [("bar.home", 200, 1_000, 120, PadZone.top), ("bar.library", 340, 1_000, 150, .top), ("bar.power", 1_800, 1_000, 48, .top),
                                        ("shelf.installed", 80, 910, 160, nil), ("shelf.all", 260, 906, 150, nil),
                                        ("chip.store", 1_300, 912, 160, nil), ("chip.sort", 1_480, 912, 190, nil), ("chip.filter", 1_690, 912, 110, nil)] as [(String, CGFloat, CGFloat, CGFloat, PadZone?)] {
            let view = NSView(frame: NSRect(x: x, y: y, width: width, height: 40))
            library.contentView!.addSubview(view)
            views.append(view)
            focus.register(id, .init(view: view, enabled: true, activate: {}, zone: zone))
        }
        func along(_ dx: Int, from start: String) -> [String] {
            focus.focus(start)
            var way: [String] = []
            while way.count < 9, focus.move(dx: dx, dy: 0, in: library, follows: false), let id = focus.focused { way.append(id) }
            return way
        }
        check(along(1, from: "shelf.installed") == ["shelf.all", "chip.store", "chip.sort", "chip.filter"], "right stays in the row: \(along(1, from: "shelf.installed"))")
        check(along(-1, from: "chip.filter") == ["chip.sort", "chip.store", "shelf.all", "shelf.installed"], "… and left: \(along(-1, from: "chip.filter"))")
        check(along(1, from: "bar.home") == ["bar.library", "bar.power"], "the bar's own row likewise: \(along(1, from: "bar.home"))")
        focus.focus("shelf.all")
        check(focus.move(dx: 0, dy: -1, in: library, follows: false) && focus.focused == "bar.home", "up goes up, to the nearest page: \(focus.focused ?? "nil")")
        focus.clear()

        // A dialog: the highlight starts on its default answer (Keep), not on the × at the top.
        let dialog = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 240), styleMask: [.titled], backing: .buffered, defer: false)
        add("dialog.close", NSRect(x: 400, y: 190, width: 32, height: 32), in: dialog)
        let keep = NSView(frame: NSRect(x: 220, y: 30, width: 90, height: 42))
        dialog.contentView!.addSubview(keep)
        views.append(keep)
        focus.register("dialog.keep", .init(view: keep, enabled: true, activate: {}, preferred: true))
        add("dialog.remove", NSRect(x: 320, y: 30, width: 110, height: 42), in: dialog)
        check(focus.move(dx: 0, dy: 1, in: dialog) && focus.focused == "dialog.keep", "a dialog starts on its default: \(focus.focused ?? "nil")")
        focus.move(dx: 1, dy: 0, in: dialog)
        check(focus.focused == "dialog.remove", "the other answer is one step away: \(focus.focused ?? "nil")")
        focus.clear()

        // The library grid: groups start their own rows, and a search's order isn't the grid's.
        // Games 0–2 installed, 3 in the store, 4–11 owned; four columns.
        func game(_ id: Int, _ install: InstallState) -> Game {
            var game = Game(appID: id, name: "Game \(id)", bottle: Engine.bottle, steamRoot: Engine.bottle.url, steamExeWindowsPath: "",
                            installDir: Engine.bottle.url, sizeOnDisk: 0)
            game.install = install
            return game
        }
        let games = (0..<3).map { game($0, .installed) } + [game(3, .inStore)] + (4..<12).map { game($0, .notInstalled) }
        let grid = GridLayout(games: games, columns: 4)
        check(grid.rows == [[0, 1, 2], [4, 5, 6, 7], [8, 9, 10, 11], [3]], "groups start new rows: \(grid.rows)")
        check(grid.index(from: 1, rows: 1) == 5, "↓ keeps the column into the next group")
        check(grid.index(from: 7, rows: -1) == 2, "↑ into a shorter row lands on its last card")
        check(grid.index(from: 0, rows: -1) == nil, "↑ from the first row leaves the grid")
        check(grid.index(from: 2, steps: 1) == 4, "→ goes on in the order on screen, past the store hit")
        check(grid.index(from: 11, steps: 1) == 3, "→ from the last owned game reaches the store hit")
        check(grid.index(from: 3, steps: 1) == 3, "→ stops at the end")

        scrolling()
        levels()

        following()
        goingAway()
        print(failures == 0 ? "✓ PadFocus" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }

    /// The pad on a long page (a game's): a page step down and up, never past either end, the
    /// highlighted control brought into view with room around it, and the right stick's speed.
    @MainActor
    static func scrolling() {
        // Where `show` scrolls to, not how smoothly: with Nightforge's "Reduce motion" on it's there at
        // once. Its animation runs on the screen's display link, which stops while the screen is locked
        // or asleep, and the page stayed at the top ("0.0", 3.11.). Only in this process: the argument
        // domain is never written to disk.
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        UserDefaults.standard.setVolatileDomain(arguments.merging([Prefs.Keys.reduceMotion: "on"]) { $1 },
                                                forName: UserDefaults.argumentDomain)
        defer { UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain) }
        for flipped in [true, false] {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 600, height: 600))
            let document = flipped ? FlippedView(frame: NSRect(x: 0, y: 0, width: 600, height: 2_000)) : NSView(frame: NSRect(x: 0, y: 0, width: 600, height: 2_000))
            scroll.documentView = document
            window.contentView = scroll
            let page = PageScroll(scroll)!
            let name = flipped ? "flipped" : "not flipped"
            // How far down the page shows, 0 at the top.
            func down() -> CGFloat { flipped ? scroll.contentView.bounds.origin.y : 1_400 - scroll.contentView.bounds.origin.y }
            page.move(by: -10_000, animated: false)
            check(abs(down()) < 1 && page.canScroll && page.visibleHeight == 600, "\(name): at the top, more below")
            check(page.move(by: 270, animated: false) && abs(down() - 270) < 1, "\(name): down by 270: \(down())")
            check(PadFocus.shared.scroll(by: 130, in: window) && abs(down() - 400) < 1, "\(name): the stick scrolls the page: \(down())")
            page.move(by: 10_000, animated: false)
            check(abs(down() - 1_400) < 1, "\(name): never past the end: \(down())")
            check(!page.move(by: 50, animated: false) && !PadFocus.shared.page(down: true, in: window), "\(name): at the end, nothing more")
            page.move(by: -10_000, animated: false)
            check(!page.move(by: -50, animated: false), "\(name): at the top, nothing above")

            // A control 1 500 points down shows with 48 points below it; one at 100 with 96 above
            // (the game bar's room).
            let control = NSView(frame: flipped ? NSRect(x: 20, y: 1_500, width: 100, height: 40)
                                               : NSRect(x: 20, y: 2_000 - 1_540, width: 100, height: 40))
            document.addSubview(control)
            page.show(control.convert(control.bounds, to: scroll.contentView), top: 96, bottom: 48)
            check(abs(down() - (1_540 + 48 - 600)) < 1, "\(name): the control below shows with room under it: \(down())")
            let high = NSView(frame: flipped ? NSRect(x: 20, y: 100, width: 100, height: 40) : NSRect(x: 20, y: 2_000 - 140, width: 100, height: 40))
            document.addSubview(high)
            page.show(high.convert(high.bounds, to: scroll.contentView), top: 96, bottom: 48)
            check(abs(down() - 4) < 1, "\(name): the one above shows with the game bar's room over it: \(down())")
            page.show(high.convert(high.bounds, to: scroll.contentView), top: 96, bottom: 48)
            check(abs(down() - 4) < 1, "\(name): already in sight: nothing moves")
        }
        check(InputRouter.stickSpeed(0.1) == 0 && InputRouter.stickSpeed(-0.1) == 0, "the stick's middle doesn't scroll")
        check(InputRouter.stickSpeed(1) == -1_600 && InputRouter.stickSpeed(-1) == 1_600, "pushed all the way: 1 600 points a second, up and down")
        check(abs(InputRouter.stickSpeed(-0.59)) < 400 && InputRouter.stickSpeed(-0.59) > 0, "half way: much slower, for reading")
    }
}

extension PadFocusTest {
    /// SwiftUI: a level kept out of sight (the library behind a game's page, at opacity 0) is off the
    /// map, though AppKit still sees its views; an open panel keeps the highlight to itself.
    @MainActor
    static func levels() {
        struct Page: View {
            var body: some View {
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading) {
                        Spacer().frame(height: 120)
                        Button("Store") {}.padFocus("behind.chip", activate: {})
                        Spacer()
                    }
                    .opacity(0)
                    .padReachable(false)
                    VStack(alignment: .leading) {
                        HStack(alignment: .top) {
                            Button("Back") {}.padFocus("page.back", activate: {})
                            Spacer()
                            // Like the downloads panel, at the top right.
                            VStack {
                                Button("Close") {}.padFocus("panel.close", activate: {})
                                Button("Cancel") {}.padFocus("panel.cancel", activate: {})
                            }
                            .padZone(.panel)
                        }
                        Spacer()
                        Button("Play") {}.padFocus("page.play", preferred: true, activate: {})
                    }
                    .padding(20)
                }
                .frame(width: 600, height: 400)
            }
        }
        // Off screen: laid out like a real window, never seen.
        let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: 600, height: 400), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: Page())
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let focus = PadFocus.shared
        focus.clear()
        check(focus.move(dx: 0, dy: -1, in: window) && focus.focused == "page.play", "the page starts on Play: \(focus.focused ?? "nil")")
        focus.move(dx: 0, dy: -1, in: window)
        check(focus.focused == "page.back", "up from Play skips what's out of sight behind the page: \(focus.focused ?? "nil")")
        check(focus.move(dx: 0, dy: 1, in: window, within: .panel) && focus.focusedZone(in: window) == .panel,
              "a step in an open panel enters it: \(focus.focused ?? "nil")")
        focus.move(dx: 0, dy: 1, in: window, within: .panel)
        check(focus.focused == "panel.cancel" && !focus.move(dx: -1, dy: 0, in: window, within: .panel),
              "the panel keeps the highlight: nothing beside it counts")
        focus.clear()
        window.orderOut(nil)
    }
}

extension PadFocusTest {
    /// A list longer than its window, a button below it, and a page with a long text between two controls: the highlight
    /// reaches everything, and what scrolls follows (24.12.2026: Settings' lower rows only came with the right stick).
    @MainActor
    static func following() {
        struct List: View {
            var body: some View {
                VStack(spacing: 0) {
                    ScrollView(.vertical) {
                        VStack(spacing: 10) {
                            ForEach(1..<21) { row in
                                Text("Row \(row)").frame(width: 400, height: 50).padFocus("list.\(row)", activate: {})
                            }
                            Color.clear.frame(width: 400, height: 1_200)
                            Text("Last").frame(width: 400, height: 50).padFocus("list.last", activate: {})
                        }
                    }
                    Text("Done").frame(width: 400, height: 40).padFocus("list.done", activate: {})
                }
                .frame(width: 600, height: 400)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: 600, height: 400), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: List())
        window.orderFrontRegardless()
        func wait(_ seconds: Double = 0.4) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
        wait(0.3)
        let focus = PadFocus.shared
        focus.clear()
        /// The highlighted control is in sight, with room to the list's edge unless it's the list's first or last.
        func inSight() -> Bool {
            guard let id = focus.focused, let frame = focus.frames(in: window)[id] else { return false }
            return id == "list.done" || (frame.minY >= 40 - 0.5 && frame.maxY <= 400.5)
        }
        focus.move(dx: 0, dy: 1, in: window)
        check(focus.focused == "list.1", "the list starts at its first row: \(focus.focused ?? "nil")")
        for row in 2...12 {
            focus.move(dx: 0, dy: 1, in: window)
            wait()
            check(focus.focused == "list.\(row)" && inSight(), "down to row \(row), and the list follows: \(focus.focused ?? "nil")")
        }
        let last = focus.frames(in: window)["list.12"] ?? .zero
        check(last.minY >= 40 + 40, "… with room to the edge: \(last.minY)")
        for _ in 13...20 { focus.move(dx: 0, dy: 1, in: window) }
        wait()
        check(focus.focused == "list.20" && inSight(), "a stick held down doesn't lose its place while it scrolls: \(focus.focused ?? "nil")")
        var steps = 0
        while focus.focused == "list.20", steps < 12 { focus.move(dx: 0, dy: 1, in: window); wait(); steps += 1 }
        check(focus.focused == "list.last" && inSight() && steps > 1, "past a long text it scrolls on first, then reaches the next: \(focus.focused ?? "nil"), \(steps) steps")
        focus.move(dx: 0, dy: 1, in: window)
        check(focus.focused == "list.done", "at the list's end on to the button below it: \(focus.focused ?? "nil")")
        focus.move(dx: 0, dy: -1, in: window)
        wait()
        check(focus.focused == "list.last", "and back up into it: \(focus.focused ?? "nil")")
        focus.focus("list.12")
        focus.reveal("list.12")
        wait()
        for row in stride(from: 11, through: 1, by: -1) {
            focus.move(dx: 0, dy: -1, in: window)
            wait(0.35)
            check(focus.focused == "list.\(row)" && inSight(), "up to row \(row): \(focus.focused ?? "nil")")
        }
        // Wide rows and rows with one narrow button at the right edge, as Settings has them (30.12.2026: "Clear" was never reached).
        struct Mixed: View {
            var body: some View {
                Text("Tab").frame(width: 80, height: 30).padFocus("mixed.tab", activate: {})
                ScrollView(.vertical) {
                    VStack(spacing: 14) {
                        HStack { Text("Stores"); Spacer(); Text("Manage").frame(width: 60, height: 30).padFocus("mixed.manage", activate: {}) }.frame(width: 500)
                        Text("One").frame(width: 500, height: 30).padFocus("mixed.one", activate: {})
                        HStack { Text("Caches"); Spacer(); Text("Clear").frame(width: 60, height: 30).padFocus("mixed.clear", activate: {}) }.frame(width: 500)
                        HStack { Text("Updates"); Spacer(); Text("Check").frame(width: 60, height: 30).padFocus("mixed.check", activate: {}) }.frame(width: 500)
                        HStack {
                            Text("Left").frame(width: 120, height: 30).padFocus("mixed.left", activate: {})
                            Spacer()
                            Text("Right").frame(width: 120, height: 24).padFocus("mixed.right", activate: {})
                        }.frame(width: 500)
                        HStack { Text("Remove").frame(width: 200, height: 30).padFocus("mixed.remove", activate: {}); Spacer() }.frame(width: 500)
                    }
                    .padding(20)
                }
                .frame(width: 600, height: 360)
            }
        }
        window.contentView = NSHostingView(rootView: VStack(spacing: 0) { Mixed() })
        wait()
        func walk(from start: String, dy: Int) -> [String] {
            focus.focus("mixed." + start)
            return (0..<6).compactMap { _ in
                let before = focus.focused
                focus.move(dx: 0, dy: dy, in: window)
                wait(0.1)
                return focus.focused == before ? nil : focus.focused.map { String($0.dropFirst(6)) }
            }
        }
        let down = walk(from: "tab", dy: 1), up = walk(from: "remove", dy: -1)
        check(down == ["manage", "one", "clear", "check", "right", "remove"], "down a page takes each row in turn: \(down)")
        check(up == ["left", "check", "clear", "one", "manage", "tab"], "… and up: \(up)")
        // A game's page: the card stands beside the buttons, not between them and the page's first one.
        struct Page: View {
            let scrolls: Bool
            var body: some View {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Back").frame(width: 80, height: 30).padFocus("page.back", activate: {})
                        HStack(alignment: .bottom) {
                            HStack {
                                Text("Play").frame(width: 200, height: 60).padFocus("page.play", preferred: true, activate: {})
                                Text("More").frame(width: 50, height: 50).padFocus("page.more", activate: {})
                            }
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text("Change").frame(height: 18).padFocus("page.change", activate: {})
                                Spacer()
                                Text("Back to Automatic").frame(height: 18).padFocus("page.reset", activate: {})
                            }
                            .frame(width: 140, height: 180)
                        }
                        .frame(width: 560, height: 260)
                        if scrolls { Text("Long").frame(width: 500, height: 900) }
                    }
                }
                .frame(width: 600, height: 360)
            }
        }
        for scrolls in [true, false] {
            window.contentView = NSHostingView(rootView: Page(scrolls: scrolls))
            wait()
            for (from, dy, to) in [("play", -1, "back"), ("back", 1, "play")] {
                focus.focus("page." + from)
                wait(0.1)
                focus.move(dx: 0, dy: dy, in: window, rows: false)
                wait(0.1)
                check(focus.focused == "page." + to, "a game's page, scrolls \(scrolls): from \(from) to \(to), past the card beside: \(focus.focused ?? "nil")")
            }
        }
        // Settings' forms build their rows as they come into sight: the ones further down don't exist yet.
        struct Rows: View {
            var body: some View {
                Form {
                    ForEach(1..<41) { row in
                        LabeledContent("Row \(row)") { Button("Press") {}.padFocus("form.\(row)", activate: {}) }
                    }
                }
                .formStyle(.grouped)
                .frame(width: 600, height: 400)
            }
        }
        window.contentView = NSHostingView(rootView: Rows())
        wait()
        focus.clear()
        focus.move(dx: 0, dy: 1, in: window)
        var row = 1, stuck = 0
        while row < 40, stuck < 3 {
            focus.move(dx: 0, dy: 1, in: window)
            wait(0.7)
            let now = focus.focused.flatMap { Int($0.dropFirst(5)) } ?? 0
            check(now == row + 1 || now == row, "down a form goes row by row: from \(row) to \(focus.focused ?? "nil")")
            stuck = now == row ? stuck + 1 : 0
            row = max(row, now)
        }
        check(row == 40, "… to its last row, built or not: \(row)")
        focus.clear()
        window.orderOut(nil)
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

extension PadFocusTest {
    /// A window's views go with the highlight still on a control among them that watches it, as a dialog's button does.
    @MainActor static func goingAway() {
        struct Dialog: View {
            var body: some View {
                Button("Play") {}.padFocus("dialog.play", preferred: true, activate: {}).frame(width: 300, height: 200)
            }
        }
        let focus = PadFocus.shared
        focus.clear()
        let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: 300, height: 200), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        var told = 0
        weak var gone: NSView?
        var listener: AnyCancellable?
        autoreleasepool {
            let content = NSHostingView(rootView: Dialog())
            window.contentView = content
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            check(focus.move(dx: 0, dy: 1, in: window) && focus.focused == "dialog.play", "the highlight stands in the window that goes: \(focus.focused ?? "nil")")
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            gone = content
            listener = focus.objectWillChange.sink { if Thread.callStackSymbols.contains(where: { $0.contains("dismantleNSView") }) { told += 1 } }
            window.orderOut(nil)
            window.contentView = nil
        }
        for _ in 0..<40 where gone != nil || focus.focused != nil { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        check(gone == nil, "its views are really gone")
        check(told == 0 && focus.focused == nil, "a window taken down under the highlight: told \(told) times in the middle of it, left on \(focus.focused ?? "nothing")")
        listener?.cancel()
    }
}

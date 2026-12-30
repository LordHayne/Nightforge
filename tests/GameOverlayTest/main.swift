// Checks the controller overlay's parts that work without a screen: the two-second hold, its steps,
// which processes belong to a game, and pausing and ending a stand-in game's process tree:
// tests/GameOverlayTest/run.sh
import AppKit
import CoreGraphics
import Foundation
import SwiftUI

@main
struct GameOverlayTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func main() {
        // No real process list: a hanging ps on this Mac doesn't stop the series (tests/Shared/FakeProcesses.swift).
        FakeProcesses.installEmpty()
        hold()
        check(GameOverlay.display(2, online: [1, 2], main: 1) == 2, "the menu stays on its screen while that is there")
        check(GameOverlay.display(2, online: [1], main: 1) == 1, "its screen has gone (a TV switched off): the one the game is on now")
        check(GameOverlay.display(2, online: [], main: nil) == nil, "no screen at all: nowhere")
        check(GameProcesses.outlivesGame("CrashReportClient.exe") && GameProcesses.outlivesGame(#"Z:\Game\EpicWebHelper.exe --type=gpu-process"#) && !GameProcesses.outlivesGame("CrashCourse.exe"),
              "a crash reporter and a browser's helper are no game, a game with crash in its name is one")
        steps()
        targets()
        presence()
        firstSeconds()
        steamSetup()
        windows()
        curtain()
        wayBack()
        wayOut()
        curtainLines()
        steamPatience()
        brandArt()
        blocks()
        card()
        mouse()
        stillness()
        standIn()
        if failures == 0 { print("✓ GameOverlay: all checks passed") }
        exit(failures == 0 ? 0 : 1)
    }

    /// A block for the menu, as a new one would be: the overlay needs no other change for it.
    struct FakeTile: OverlayTile {
        let id: String
        let zone: OverlayZone
        var title: String { id }
        var answer = OverlayAvailability.ready
        func availability(in context: OverlayContext) -> OverlayAvailability { answer }
        func view(in context: OverlayContext, metrics: OverlayMetrics) -> AnyView { AnyView(EmptyView()) }
    }

    /// The menu's blocks: what shows, where, and the sizes.
    static func blocks() {
        let ids = { (tiles: [any OverlayTile]) in tiles.map(\.id) }
        let pad = ControllerStatus(name: "DualSense Wireless Controller", battery: 0.8)
        check(ids(OverlayTiles.visible(in: OverlayContext(pads: [pad]))) == ["clock", "pads"],
              "the top line – the clock, the controllers; no row without what it needs")
        check(ids(OverlayTiles.visible(in: OverlayContext())) == ["clock"], "no controller: nothing for them")
        check(ids(OverlayTiles.visible(in: OverlayContext(stillness: .paused))) == ["clock"], "a game that stands still: no words about it")
        for runsOn in [OverlayStillness.hearsPad, .silenced] {
            check(ids(OverlayTiles.visible(in: OverlayContext(stillness: runsOn))) == ["clock", "session"], "one that goes on under the menu says so")
        }
        let mixed: [any OverlayTile] = [
            FakeTile(id: "tool", zone: .tool), FakeTile(id: "volume", zone: .control),
            FakeTile(id: "gone", zone: .control, answer: .hidden), FakeTile(id: "later", zone: .control, answer: .nextStart("next start")),
            FakeTile(id: "top", zone: .corner),
        ]
        check(ids(OverlayTiles.visible(mixed, in: OverlayContext())) == ["top", "volume", "later", "tool"],
              "a new block only says its zone: sorted in, kept in its order, hidden when it means nothing here")
        sizes()
    }

    /// The live test of 8.11.: too big for Full HD, and more so on the Mac.
    static func sizes() {
        let tv = OverlayMetrics(height: 1080, seat: .sofa)
        check(tv.text(24) == 24 && tv.text(28) == 28 && tv.text(6) == 6,
              "a TV keeps the board's sizes: 24 at the least, 28 on the buttons, a 6-point ring")
        check(tv(600) <= 480, "… and the room around them shrinks")
        check(tv.heading(36) >= 28 && tv.heading(44) * 0.7 >= 24 && tv.heading(34) >= 24,
              "a question stays main text, the clock small text, a long name shrunk to its limit too")
        check(tv.top == 54 && tv.trailing == 54, "the board's 5 % from the top, as far from the side, on a TV")

        let tv4K = OverlayMetrics(height: 2160, seat: .sofa)
        check(tv4K(600) == 2 * tv(600) && tv4K.text(24) == 48 && tv4K.top == 108,
              "3840×2160 points on a TV: twice everything, so the same share of the picture")
        check(OverlayMetrics(height: 200, seat: .sofa).unit == 0.7, "a very small TV mode: smaller, but not unreadable")

        let macBook = OverlayMetrics(height: 982, seat: .desk)
        check(macBook(600) / 1512 <= 0.25, "on a MacBook smaller: at most a quarter of its width")
        check(macBook.text(24) >= 13, "… and nothing under what a Mac's own text is")
        check(macBook.top < tv.top && macBook.trailing < tv.trailing, "no 5 % on a desk: a screen shows its whole picture")

        let monitor = OverlayMetrics(height: 1080, seat: .desk)
        check(monitor(600) < tv(600) && monitor.text(24) < tv.text(24), "the same Full HD on a desk: smaller than on a TV")
        let monitor4K = OverlayMetrics(height: 2160, seat: .desk)
        check(monitor4K.unit == 1.5 && monitor4K.text(24) >= 19, "3840×2160 points on a desk: it grows, not tiny")
        check(monitor4K(600) < tv4K(600), "… and still less than on a TV of that size")
        check(OverlayMetrics(height: 800, seat: .desk).unit == 1, "a small Mac screen: the desk's size, no smaller")
    }

    /// The card of 23.12.: its rows, what each offers where, the pad's values, its size. Nothing here changes the Mac's
    /// volume, takes a picture or keeps a setting: only the rules are run, never the bridge to the Mac.
    static func card() {
        let ids = { (tiles: [any OverlayTile]) in tiles.map(\.id) }
        let volume = SystemVolume.State(volume: 0.5, muted: false, canMute: true)
        var full = OverlayContext(stillness: .paused, pads: [ControllerStatus(name: "DualSense", battery: 0.8)])
        full.platform = .windows
        full.graphics = .dxmt
        full.volume = volume
        full.screenRecording = true
        full.download = OverlayDownload(name: "Valheim", fraction: 0.62, secondsLeft: 480)
        check(ids(OverlayTiles.visible(in: full)) == ["clock", "pads", "volume", "frames", "shot", "download"],
              "everything there: the top line, then the rows – volume, graphics, picture, download")
        check(OverlayTiles.stops(in: full) == ["overlay.volume", "overlay.frames", "overlay.shot"],
              "the pad stops on the rows that do something, top to bottom; the download is only looked at")
        check(OverlayTiles.summary(in: full).contains("frames (next start)"), "wine.log says which blocks show, and how")
        var paged = full
        paged.page = true
        check(OverlayTiles.stops(in: paged) == ["overlay.volume", "overlay.frames", "overlay.page", "overlay.shot"],
              "a page the game wanted to open has a row, and only then (PageCatch)")

        // The frame rate, per platform and graphics path.
        func frames(_ platform: Platform?, _ graphics: GraphicsLayer?, handsOff: Bool = false) -> OverlayAvailability {
            OverlayRules.frameAvailability(platform: platform, graphics: graphics, handsOff: handsOff)
        }
        let nextStart = OverlayAvailability.nextStart(L10n.t("Applies from the next start."))
        check(frames(.windows, .dxmt) == nextStart && frames(.windows, .dxvk) == nextStart,
              "DXMT and DXVK: from the next start, they read the limit once")
        check(frames(.windows, .d3dmetal) == nextStart, "D3DMetal: from the next start too, live waits for its probe")
        check(frames(.windows, nil) == nextStart, "a way not known (a bottle of the player's): the config is written all the same")
        check(frames(.mac, nil) == .hidden && frames(.mac, .dxmt) == .hidden, "a Mac version's frame rate is its own: no card")
        check(frames(.windows, .wined3d) == .hidden, "WineD3D: no limit reaches it")
        check(frames(.windows, .d3dmetal, handsOff: true) == .hidden, "D3DMetal in a game with an anti-cheat: never limited, no card")
        check(frames(.windows, .dxmt, handsOff: true) == nextStart, "… DXMT there still reads its config")
        check(frames(nil, nil) == .hidden, "no game known: nothing")
        var mac = full
        mac.platform = .mac
        check(!ids(OverlayTiles.visible(in: mac)).contains("frames") && OverlayTiles.stops(in: mac) == ["overlay.volume", "overlay.shot"],
              "a Mac version: no frame-rate card, the pad goes past it")

        // The volume, and where it isn't.
        var noVolume = full
        noVolume.volume = nil
        check(!ids(OverlayTiles.visible(in: noVolume)).contains("volume"), "an output without volume in software (HDMI): no card")
        check(OverlayRules.volumeStep(volume, dx: 1) == 0.5625 && OverlayRules.volumeStep(volume, dx: -1) == 0.4375,
              "left and right: a sixteenth, as the Mac's keys go")
        check(OverlayRules.volumeStep(SystemVolume.State(volume: 1, muted: false, canMute: true), dx: 1) == nil
              && OverlayRules.volumeStep(SystemVolume.State(volume: 0, muted: false, canMute: true), dx: -1) == nil,
              "at the end of the scale a press changes nothing")
        let muted = SystemVolume.State(volume: 0.5, muted: true, canMute: true)
        check(OverlayRules.volumeStep(muted, dx: -1) == nil, "left while muted: it stays muted")
        check(OverlayRules.volumeStep(muted, dx: 1) == 0.5625, "right while muted: the sound back, a step up")
        check(OverlayRules.volumeStep(volume, dx: 0) == nil, "up and down don't touch it")
        check(OverlayRules.volumeLabel(volume) == Format.percent(50) && OverlayRules.volumeLabel(muted) == L10n.t("Sound off"), "its value beside its title")

        // The graphics choice: the options sheet's two stellungen.
        check(OverlayRules.modeChoices == [.automatic, .fastest], "the card switches between Automatic and Fastest, as the sheet has them")
        check(OverlayRules.nextMode(.automatic, dx: 1) == .fastest && OverlayRules.nextMode(.fastest, dx: -1) == .automatic,
              "right to Fastest, left back to Automatic")
        check(OverlayRules.nextMode(.automatic, dx: -1) == nil && OverlayRules.nextMode(.fastest, dx: 1) == nil
              && OverlayRules.nextMode(.automatic, dx: 0) == nil, "… and they stop at the ends")
        check(OverlayRules.nextMode(.automatic, dx: 1, wrap: true) == .fastest && OverlayRules.nextMode(.fastest, dx: 1, wrap: true) == .automatic,
              "A turns it round")
        for other in [GraphicsPreset.custom, .compatible, .balanced] {
            check(OverlayRules.nextMode(other, dx: 1) == nil && OverlayRules.nextMode(other, dx: -1) == nil
                  && OverlayRules.nextMode(other, dx: 1, wrap: true) == nil && !OverlayRules.canSwitchMode(other),
                  "\(other): shown, never switched")
            var fixed = full
            fixed.preset = other
            check(ids(OverlayTiles.visible(in: fixed)).contains("frames") && !OverlayTiles.stops(in: fixed).contains("overlay.frames"),
                  "\(other): the row stands there, the pad goes past: A would do nothing")
        }
        check(OverlayRules.modeLabel(.automatic) == MenuNames.stellungA && OverlayRules.modeLabel(.fastest) == MenuNames.stellungB
              && OverlayRules.modeLabel(.custom) == L10n.t("Custom"), "the sheet's names")
        // "Applies from the next start." stands there once, under what was just changed.
        func reasons(_ context: OverlayContext) -> [String: String] {
            Dictionary(uniqueKeysWithValues: OverlayTiles.all.compactMap { tile in OverlayRules.reason(tile, in: context).map { (tile.id, $0) } })
        }
        var changed = full
        changed.hud = OverlayHUD(shown: false, reach: .nextStart)
        check(reasons(changed).isEmpty, "opened and nothing changed: no sentence at all")
        changed.changed = "frames"
        check(reasons(changed) == ["frames": L10n.t("Applies from the next start.")], "the graphics changed: said there, not at the HUD too (\(reasons(changed)))")
        changed.changed = "hud"
        check(reasons(changed) == ["hud": L10n.t("Applies from the next start.")], "then the HUD: said there (\(reasons(changed)))")
        changed.hud?.reach = .live
        changed.stillness = .silenced
        check(reasons(changed).isEmpty, "a HUD that switches at once in a game that runs on: nothing to say")
        changed.stillness = .paused
        check(reasons(changed) == ["hud": L10n.t("Goes away once you continue playing.")], "in a stopped one: when it is seen (\(reasons(changed)))")

        // Kept as the options sheet keeps it (GameOptions.choose).
        let plain = GameOptions()
        let toFastest = OverlayRules.withMode(plain, .fastest)
        var expected = GameOptions()
        expected.choose(.fastest)
        check(toFastest == expected && toFastest?.preset == .fastest && toFastest?.frameLimit == nil && toFastest?.graphics == .automatic,
              "Automatic to Fastest: what the sheet saves")
        check(toFastest.flatMap { OverlayRules.withMode($0, .automatic) } == plain, "and back: the options as they were")
        check(OverlayRules.withMode(plain, .automatic) == nil, "the same choice: nothing to save")
        var own = GameOptions()
        own.frameLimit = 40
        own.upscaling = .on
        own.graphics = .dxvk
        own.preset = .custom
        check(OverlayRules.withMode(own, .fastest) == nil && OverlayRules.withMode(own, .automatic) == nil,
              "Custom: the player's own values are never overwritten")
        var compatible = GameOptions()
        compatible.choose(.compatible)
        check(OverlayRules.withMode(compatible, .fastest) == nil, "Most compatible stays as it is")
        check(OverlayRules.withMode(plain, .custom) == nil && OverlayRules.withMode(plain, .compatible) == nil, "the card only ever picks the two")

        // The picture: never macOS's question.
        check(OverlayRules.shotAvailability(nil) == .hidden, "no game window to take: no card")
        check(OverlayRules.shotAvailability(true) == .ready, "Screen Recording given: A takes it")
        check(OverlayRules.shotAvailability(false) == .hidden, "without it: no row, and no explanation in the menu")
        var noRight = full
        noRight.screenRecording = false
        check(OverlayTiles.stops(in: noRight) == ["overlay.volume", "overlay.frames"], "… and no stop for the pad")
        check(OverlayRules.shotNote(.saved(URL(fileURLWithPath: "/tmp/x.png")), folderName: "Desktop") == L10n.t("Saved in “%@”", "Desktop"),
              "after the picture: where it went, in a line")
        check(!OverlayRules.shotNote(.noWindow, folderName: "").isEmpty
              && OverlayRules.shotNote(.failed, folderName: "") == OverlayRules.shotNote(.needsPermission, folderName: ""), "what went wrong, in a line")

        // The download.
        let download = OverlayDownload(name: "Valheim", fraction: 0.629, secondsLeft: 480, others: 2)
        check(OverlayRules.downloadPercent(download) == Format.percent(62), "how far, never ahead of itself")
        let downloadLine = OverlayRules.downloadLine(download)
        check(downloadLine.hasPrefix("Valheim · ") && downloadLine.contains(L10n.t("%ld more", 2)), "its name, the time left, how many more (\(downloadLine))")
        check(OverlayRules.downloadLine(OverlayDownload(name: "Valheim", fraction: 0.1)) == "Valheim", "no speed known yet: only the name")
        check(OverlayRules.downloadFacts(download).count == 2 && !OverlayRules.downloadFacts(download).joined().contains("Valheim"),
              "the time left and how many more stand by themselves: only the name is cut off")
        downloads()

        // The ways out, and what lets the game run on.
        check(OverlayRules.ways(lateController: false) == ["overlay.continue", "overlay.nightforge", "overlay.quit"], "Continue Playing first, Quit Game last")
        check(OverlayRules.ways(lateController: true).first == "overlay.restart", "a late controller: the restart first")
        check(Set(OverlayTiles.stops(in: full)).isDisjoint(with: OverlayRules.ways(lateController: true)),
              "A on a block never leaves the menu: the blocks and the ways are apart")
        check(GameOverlay.defaultButton(.menu) == "overlay.continue", "the highlight still starts on Continue Playing")
        check(GameOverlay.transition(.menu, .back) == (.menu, .close) && !OverlayRules.mayRunOn(padIdle: false, waited: 0.1),
              "B: the menu goes, the game waits for B to come up")
        check(OverlayRules.mayRunOn(padIdle: true, waited: 0.05), "… and runs on once nothing is held")

        // Its width, and the TV's step up.
        let tv = OverlayMetrics(height: 1080, seat: .sofa)
        check(abs(tv.bar(screenWidth: 1920) - 480) < 0.5, "on a TV a quarter of 1920 points: a third was far too large (23.12.)")
        check(abs(tv.bar(screenWidth: 1920, textScale: TextLevels.tv) - 480) < 0.5 && tv.textScale(TextLevels.tv) == 1,
              "a TV's own text size changes nothing: the menu's sizes are a TV's already")
        check(tv.textScale(TextLevels.tvLarger) > 1.1 && tv.bar(screenWidth: 1920, textScale: TextLevels.tvLarger) > 540, "Larger text still does")
        let macBook = OverlayMetrics(height: 982, seat: .desk)
        check(abs(macBook.bar(screenWidth: 1512) / 1512 - 0.25) < 0.03, "on a MacBook about a quarter")
        check(macBook.textScale(TextLevels.larger) == TextLevels.larger, "on a desk Larger text counts as everywhere")
        check(OverlayMetrics(height: 2160, seat: .sofa).bar(screenWidth: 1920) == 1920 * 0.4, "never past 40 % of the screen")
        check(tv.text(24) > macBook.text(24) * 1.5, "on a TV a step bigger, read from three metres")

        check(Glass.leaf.thick && !Glass.leaf.frosted, "the card's glass: the console-mode question's, without the blur over a running game")
    }

    /// A row as a new one would be, that notes what was done to it.
    struct RecordingTile: OverlayTile {
        final class Record { var done: [String] = [] }
        let id = "recording"
        let zone = OverlayZone.control
        var title: String { id }
        let record: Record
        var clickAdjusts: Bool
        func availability(in context: OverlayContext) -> OverlayAvailability { .ready }
        func focus(in context: OverlayContext) -> OverlayFocus? {
            OverlayFocus(id: "overlay.recording", activate: { record.done.append("A") },
                         adjust: { record.done.append($0 < 0 ? "left" : "right") }, clickAdjusts: clickAdjusts)
        }
        func view(in context: OverlayContext, metrics: OverlayMetrics) -> AnyView {
            AnyView(Color.clear.frame(height: 60))
        }
    }

    /// Which download the card shows: the first one stood there with its percent, paused or not.
    static func downloads() {
        func game(_ id: Int, _ name: String, _ fraction: Double?, _ change: (inout Game) -> Void = { _ in }) -> Game {
            var game = Game(gameID: .steam(id), name: name, bottle: Engine.bottle, steamRoot: Engine.bottle.url, steamExeWindowsPath: "",
                            installDir: Engine.bottle.url, sizeOnDisk: 1_000)
            game.install = .downloading(fraction)
            change(&game)
            return game
        }
        func shown(_ games: [Game], rates: [GameID: DownloadRate] = [:], stopped: Bool = false) -> OverlayDownload? {
            OverlayRules.download(of: games, rates: rates, storeStopped: stopped)
        }
        let paused = game(1, "Paused", 0.8) { $0.downloadPaused = true }, full = game(2, "No room", 0.5) { $0.downloadNeedsSpace = 9 }
        let begun = game(3, "Preparing", nil), loads = game(4, "Loads", 0.25)
        var rate = DownloadRate()
        rate.report(bytes: 250, speed: 10, at: Date())
        check(shown([]) == nil, "no download: no card")
        check(shown([paused, full, begun, loads], rates: [.steam(4): rate]) == OverlayDownload(name: "Loads", fraction: 0.25, secondsLeft: 75, others: 3),
              "the one that gets on, with its time: \(String(describing: shown([paused, full, begun, loads], rates: [.steam(4): rate])))")
        check(shown([paused, begun])?.name == "Preparing" && shown([paused, begun])?.note == L10n.t("Preparing …"), "one just begun before a paused one")
        check(shown([paused], rates: [.steam(1): rate]) == OverlayDownload(name: "Paused", fraction: 0.8, note: L10n.t("Paused")), "paused: says so, no time left")
        check(shown([full])?.note == L10n.t("Paused – not enough space"), "no room: says so")
        // Epic's and GOG's line: the reason, and the one whose turn hasn't come stands behind the one that starts.
        let noNetwork = game(5, "No network", 0.3) { $0.downloadPaused = true; $0.downloadWait = .offline }, behind = game(6, "Behind", 0.6) { $0.downloadWait = .turn }
        check(shown([noNetwork])?.note == L10n.t("Paused – no internet"), "no network: says so")
        check(shown([behind, begun])?.name == "Preparing" && shown([behind])?.note == L10n.t("Waiting in line"), "one that waits its turn isn't \"Preparing …\", nor shown before the one that is")
        let long = game(7, "Far away", 0.3) { $0.downloadPaused = true; $0.downloadWait = .drive("Samsung Portable SSD T7") }
        check(shown([long])?.note == L10n.t("Paused"), "a reason too long for the card stays with the Downloads list: \(shown([long])?.note ?? "-")")
        check(shown([loads], rates: [.steam(4): rate], stopped: true) == OverlayDownload(name: "Loads", fraction: 0.25, note: L10n.t("Stopped")), "its store has gone: stopped")
        check(OverlayRules.downloadLine(OverlayDownload(name: "Paused", fraction: 0.8, note: L10n.t("Paused"), others: 1)) == "Paused · \(L10n.t("Paused")) · \(L10n.t("%ld more", 1))",
              "its line: the name, why, how many more")
    }

    /// The mouse on a row (audit 0.4, OV3: a click on the volume card muted the Mac, and the mouse couldn't
    /// change the volume): left of the middle is left, right of it right; mute stays A on the pad.
    static func mouse() {
        var full = OverlayContext()
        full.platform = .windows
        full.volume = SystemVolume.State(volume: 0.5, muted: false, canMute: true)
        full.screenRecording = true
        let clickAdjusts = Dictionary(uniqueKeysWithValues: OverlayTiles.all.compactMap { tile in
            tile.focus(in: full).map { (tile.id, $0.clickAdjusts && $0.adjust != nil) }
        })
        check(clickAdjusts == ["volume": true, "frames": false, "hud": false, "shot": false],
              "a click changes the volume by its side; on the frame rate, the HUD and the picture it stays A (\(clickAdjusts))")

        MainActor.assumeIsolated {
            _ = NSApplication.shared
            for adjusts in [true, false] {
                let record = RecordingTile.Record()
                let card = OverlayRow(tile: RecordingTile(record: record, clickAdjusts: adjusts), context: full,
                                       metrics: OverlayMetrics(height: 1080, seat: .desk))
                // Off screen: laid out like a real window, never seen.
                let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: 400, height: 200), styleMask: [.borderless],
                                      backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.contentView = NSHostingView(rootView: card.frame(width: 400, height: 200))
                window.orderFrontRegardless()
                settle(window)
                for x in [20.0, 180, 220, 380] { click(window, at: NSPoint(x: x, y: 100)) }
                let expected = adjusts ? ["left", "left", "right", "right"] : ["A", "A", "A", "A"]
                check(record.done == expected, "clicks across the card, left to right, adjusting \(adjusts): \(record.done)")
                // The pad's A is what it was.
                record.done = []
                PadFocus.shared.focus("overlay.recording")
                PadFocus.shared.focusedItem(in: window)?.activate()
                check(record.done == ["A"], "A on the pad: still A (\(record.done))")
                PadFocus.shared.clear()
                window.orderOut(nil)
                window.contentView = nil
            }
        }
    }

    /// Lays a test window out and lets SwiftUI and Core Animation catch up.
    @MainActor static func settle(_ window: NSWindow) {
        for _ in 0..<3 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
    }

    /// A left click at `point` (the window's coordinates), handed to the window itself: the real pointer stays put.
    @MainActor static func click(_ window: NSWindow, at point: NSPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                 windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                                                 pressure: type == .leftMouseDown ? 1 : 0) else { continue }
            window.sendEvent(event)
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    /// What the overlay does to a game, and when it may run on.
    static func stillness() {
        check(OverlayRules.stillness(platform: .windows, onlineOnly: false, handsOff: false) == .paused, "a Windows game is stopped")
        check(OverlayRules.stillness(platform: .windows, onlineOnly: true, handsOff: false) == .paused,
              "… an online one too, until winebus can keep the pad from it")
        check([false, true].allSatisfy { OverlayRules.stillness(platform: .windows, onlineOnly: $0, handsOff: true) == .hearsPad },
              "… never one with an anti-cheat, online or not")
        check([false, true].allSatisfy { OverlayRules.stillness(platform: .mac, onlineOnly: false, handsOff: $0) == .paused }, "a Mac version is stopped")
        check(OverlayRules.stillness(platform: .mac, onlineOnly: true, handsOff: false) == .hearsPad, "an online Mac version can't be: the overlay says so")
        check(OverlayRules.runsOnIfSilent(platform: .windows, onlineOnly: true, handsOff: false), "an online Windows game runs on if the driver answers")
        check(OverlayRules.runsOnIfSilent(platform: .windows, onlineOnly: false, handsOff: true), "… one with an anti-cheat waits for the answer too")
        check(!OverlayRules.runsOnIfSilent(platform: .windows, onlineOnly: false, handsOff: false), "… any other is stopped")
        check(!OverlayRules.runsOnIfSilent(platform: .mac, onlineOnly: true, handsOff: true), "… a Mac version has no such driver")
        check(OverlayRules.settled(heard: true, handsOff: false) == .silenced && OverlayRules.settled(heard: false, handsOff: false) == .paused,
              "an online game: the answer decides whether it stands")
        check(OverlayRules.settled(heard: true, handsOff: true) == .silenced && OverlayRules.settled(heard: false, handsOff: true) == .hearsPad,
              "… with an anti-cheat it runs on without one, and the overlay says that it hears the pad")
        check(!OverlayRules.mayRunOn(padIdle: false, waited: 0.2), "a held button: it waits")
        check(OverlayRules.mayRunOn(padIdle: true, waited: 0), "nothing held: at once")
        check(OverlayRules.mayRunOn(padIdle: false, waited: OverlayRules.releaseLimit), "a stick kept pushed: not for ever")

        check(OverlayRules.said(.paused, processes: 0) == nil && OverlayRules.said(.paused, processes: 1) == .paused
              && OverlayRules.said(.hearsPad, processes: 0) == .hearsPad, "\"paused\" only with something stopped")
        check(GameProcesses.started(getpid()) != nil, "a process knows when it started")
    }

    /// Both sticks – or ☰ and ⧉ on a pad without stick buttons – held for two seconds, once per hold.
    static func hold() {
        // The overlay never takes the keys from a game with a picture (The Forest went into the Dock, 8.11.).
        check(!GameOverlay.takesKeys(.menu), "the menu over a game leaves it its keys")
        check(!GameOverlay.takesKeys(.confirmQuit) && !GameOverlay.takesKeys(.quitting), "… so does the question after it")
        check(GameOverlay.takesKeys(.notStarting), "\"Not starting?\" has no picture to lose: the keyboard works there")
        check(GameOverlay.runsUnder(centered: false, paused: false), "the side bar over a game that isn't stopped: the game runs under it")
        check(!GameOverlay.runsUnder(centered: false, paused: true), "a stopped game sees nothing")
        check(!GameOverlay.runsUnder(centered: true, paused: false), "a question about a start has no picture under it yet")
        check(((try? String(contentsOfFile: "Sources/Nightforge/InputRouter.swift", encoding: .utf8)) ?? "").contains("gameRunsUnderOverlay: GameOverlay.gameRunsUnder"),
              "the pointer's rule is told so")
        let padFolder = FileManager.default.temporaryDirectory.appendingPathComponent("pad-late-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: padFolder) }
        func file(_ path: String) {
            let url = padFolder.appendingPathComponent(path)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: url.path, contents: Data())
        }
        check(!LibraryModel.readsPadsOnlyAtStart(installDir: padFolder), "an empty folder: nothing known")
        file("gameinfo.txt")
        check(!LibraryModel.readsPadsOnlyAtStart(installDir: padFolder), "gameinfo.txt alone isn't Source")
        try? FileManager.default.removeItem(at: padFolder)
        file("bin/engine.dll")
        check(!LibraryModel.readsPadsOnlyAtStart(installDir: padFolder), "an engine.dll alone isn't Source (other games ship one)")
        file("left4dead2/gameinfo.txt")
        check(LibraryModel.readsPadsOnlyAtStart(installDir: padFolder), "Left 4 Dead 2's layout")
        file("gameinfo.txt")
        check(LibraryModel.readsPadsOnlyAtStart(installDir: padFolder), "gameinfo.txt in the game's own folder too")
        // "A controller came late" belongs to one game; "Restart Game" hands over only for its own end.
        MainActor.assumeIsolated {
            GameOverlay.lateController = true
            GameOverlay.gameEnded()
            check(!GameOverlay.lateController, "the late controller's note ends with its game")
        }
        check(LibraryModel.endRestarts("a", ended: ["a", "b"]) && !LibraryModel.endRestarts("c", ended: ["a"]), "only the game to restart")
        // Which buttons count: never the PS/Xbox button (Apple's Game Overlay) or Create alone.
        check(OverlayHold.chord(leftStick: true, rightStick: true, menu: false, view: false), "both sticks pressed")
        check(!OverlayHold.chord(leftStick: true, rightStick: false, menu: true, view: true), "one stick, even with ☰ and ⧉: no")
        check(!OverlayHold.chord(leftStick: false, rightStick: false, menu: true, view: true),
              "☰ and ⧉ don't count on a pad with stick buttons (Create carries macOS's share gestures)")
        check(OverlayHold.chord(leftStick: nil, rightStick: nil, menu: true, view: true), "a pad without stick buttons: ☰ and ⧉")
        check(!OverlayHold.chord(leftStick: nil, rightStick: nil, menu: true, view: false), "☰ alone: the game's menu")

        var hold = OverlayHold()
        check(!hold.update(pressed: true, now: 100), "pressed: not yet")
        check(hold.due == 102, "due two seconds after the press")
        check(!hold.update(pressed: true, now: 101.5), "1.5 s: not yet")
        check(hold.update(pressed: true, now: 102), "2 s: the overlay")
        check(hold.due == nil, "nothing due once it fired")
        check(!hold.update(pressed: true, now: 105), "held on: only once")
        check(!hold.update(pressed: false, now: 106), "let go")
        check(hold.since == nil, "let go: no hold")
        check(!hold.update(pressed: true, now: 107), "held again: the next hold starts")
        check(hold.update(pressed: true, now: 109), "and fires again after two seconds (closing the overlay)")

        var short = OverlayHold()
        _ = short.update(pressed: true, now: 0)
        _ = short.update(pressed: false, now: 0.5)
        check(!short.update(pressed: true, now: 1.75), "a short press (a game's own use) doesn't count towards the next")
        check(!short.update(pressed: true, now: 3.5), "the new press counts from its own start")
        check(short.update(pressed: true, now: 3.75), "two seconds after the new press")

        // Two pads: the first holds, the second keeps reporting its stick.
        var two = OverlayHold()
        check(!two.update(pressed: OverlayHold.stillHeld(thisPad: true, holdUnderWay: two.since != nil, anyPad: false), now: 10), "player 1 holds")
        check(OverlayHold.stillHeld(thisPad: false, holdUnderWay: two.since != nil, anyPad: true), "player 2's stick isn't player 1 letting go")
        check(!two.update(pressed: OverlayHold.stillHeld(thisPad: false, holdUnderWay: two.since != nil, anyPad: true), now: 11), "1 s in, player 2 reporting")
        check(two.update(pressed: OverlayHold.stillHeld(thisPad: false, holdUnderWay: two.since != nil, anyPad: true), now: 12),
              "the hold reaches its two seconds with player 2 reporting")
        check(!two.update(pressed: OverlayHold.stillHeld(thisPad: false, holdUnderWay: two.since != nil, anyPad: true), now: 15),
              "it fired once: player 2's events don't start it over")
        check(!OverlayHold.stillHeld(thisPad: false, holdUnderWay: two.since != nil, anyPad: false), "let go on every pad: over")
        var looked = false
        func lookedAtPads() -> Bool { looked = true; return false }
        check(!OverlayHold.stillHeld(thisPad: false, holdUnderWay: false, anyPad: lookedAtPads()) && !looked,
              "no hold under way: the other pads aren't looked at, an event comes hundreds of times a second")
    }

    /// B steps back, the PS button goes back to the game, a game is only quit from the question.
    static func steps() {
        typealias T = (OverlayStep, GameOverlay.Effect)
        func expect(_ from: OverlayStep, _ event: OverlayEvent, _ result: T, _ message: String) {
            let got = GameOverlay.transition(from, event)
            check(got.0 == result.0 && got.1 == result.1, message + " (\(got))")
        }
        expect(.menu, .back, (.menu, .close), "B in the choice: back to the game")
        expect(.menu, .resume, (.menu, .close), "Continue Playing or the sticks held again: back to the game")
        expect(.menu, .askQuit, (.confirmQuit, .none), "Quit Game asks first")
        expect(.menu, .restart, (.quitting, .restart), "Restart Game after a late controller: ends and starts again, no question")
        expect(.confirmQuit, .restart, (.confirmQuit, .none), "no restart from the quit question")
        expect(.menu, .quit, (.menu, .none), "no quitting without the question")
        expect(.menu, .nightforge, (.menu, .nightforge), "Go to Nightforge")
        expect(.confirmQuit, .back, (.menu, .none), "B in the question: back to the choice")
        // "Not starting?" has no menu: Cancel went to one all the same, and the box in the middle stood empty.
        check(GameOverlay.transition(.confirmQuit, .back, openedFor: .notStarting) == (.notStarting, .none), "asked from \"Not starting?\": back to that")
        check(GameOverlay.transition(.confirmQuit, .resume, openedFor: .notStarting) == (.confirmQuit, .close), "… and the sticks held close it there too")
        expect(.confirmQuit, .resume, (.confirmQuit, .close), "the sticks held in the question: back to the game")
        expect(.confirmQuit, .quit, (.quitting, .quit), "confirmed: quitting")
        expect(.confirmQuit, .nightforge, (.confirmQuit, .none), "the question first")
        for event in [OverlayEvent.back, .resume, .askQuit, .quit, .nightforge] {
            expect(.quitting, event, (.quitting, .none), "while quitting nothing else (\(event))")
        }
        // "Not starting?" over the curtain: keep waiting, go to Nightforge, or quit after the question.
        expect(.notStarting, .resume, (.notStarting, .close), "Keep Waiting: the curtain stays, the question goes")
        expect(.notStarting, .back, (.notStarting, .close), "B: keep waiting too")
        expect(.notStarting, .nightforge, (.notStarting, .nightforge), "Go to Nightforge")
        expect(.notStarting, .askQuit, (.confirmQuit, .none), "Quit Game asks first here too")
        expect(.notStarting, .quit, (.notStarting, .none), "no quitting without the question")
        expect(.stuck, .back, (.stuck, .close), "no game yet, B: keep waiting")
        expect(.stuck, .resume, (.stuck, .close), "Keep Waiting")
        expect(.stuck, .nightforge, (.stuck, .nightforge), "Go to Nightforge")
        expect(.stuck, .askQuit, (.stuck, .none), "nothing to quit")
        expect(.stuck, .quit, (.stuck, .none), "nothing to quit, ever")
        check(GameOverlay.defaultButton(.stuck) == "overlay.wait", "the safe answer first")
        // The root question (step E6): only its two answers; every way out of it is a no.
        expect(.trustRoot, .trust, (.trustRoot, .trust), "Add and Start: yes")
        expect(.trustRoot, .dontTrust, (.trustRoot, .dontTrust), "Don't Add: no")
        expect(.trustRoot, .back, (.trustRoot, .dontTrust), "B or Esc: no")
        expect(.trustRoot, .resume, (.trustRoot, .dontTrust), "the sticks held: no, never a question left without an answer")
        expect(.trustRoot, .quit, (.trustRoot, .none), "nothing to quit from it")
        expect(.trustRoot, .nightforge, (.trustRoot, .none), "nor to leave it another way")
        expect(.trustRoot, .askQuit, (.trustRoot, .none), "nor a quit question")
        expect(.menu, .trust, (.menu, .none), "an answer outside the question is nothing")
        check(GameOverlay.takesKeys(.trustRoot) && GameOverlay.defaultButton(.trustRoot) == "overlay.trust",
              "the keyboard works there, and the highlight starts on the board's main button")
        check(GameOverlay.takesKeys(.stuck), "no picture to lose: Esc and the arrows work")
        // The highlight starts on the safe answer, by its id: the first press already answers.
        check(GameOverlay.defaultButton(.menu) == "overlay.continue", "the choice: Continue Playing")
        check(GameOverlay.defaultButton(.notStarting) == "overlay.wait", "\"Not starting?\": Keep Waiting")
        check(GameOverlay.defaultButton(.confirmQuit) == "overlay.cancel", "the question: Cancel")
        check(GameOverlay.defaultButton(.quitting) == nil, "quitting: nothing to press")
    }

    /// Which processes are the game's: its folder, what it started, never the Wine session or Steam.
    static func targets() {
        let fixture = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("processes.txt")
        let table = GameProcesses.parse((try? String(contentsOf: fixture, encoding: .utf8)) ?? "")
        check(table.count == 19, "the ps fixture reads as 19 processes (\(table.count))")
        let l4d2 = GameProcesses.targets(windows: #"\steamapps\common\Left 4 Dead 2\"#, mac: nil, in: table, me: 401)
        check(l4d2 == [7000, 7010, 7030], "Left 4 Dead 2: the game, its crash handler and what that started – not conhost, not Left 4 Dead (\(l4d2))")
        let overcooked = GameProcesses.targets(windows: #"\Epic Games\Overcooked2\"#, mac: nil, in: table, me: 401)
        check(overcooked == [8000, 8010], "an Epic game (\(overcooked))")
        let nms = GameProcesses.targets(windows: nil, mac: "/Users/tester/Library/Application Support/Steam/steamapps/common/No Man's Sky",
                                        in: table, me: 401)
        check(nms == [9000, 9010], "a Mac game and its helper, not a shell that only names the folder (\(nms))")
        check(GameProcesses.targets(windows: #"\steamapps\common\Gone\"#, mac: nil, in: table, me: 401).isEmpty, "a game that isn't running")
        check(GameProcesses.targets(windows: nil, mac: nil, in: table, me: 401).isEmpty, "nothing to go by")
        // In front while the curtain watches: another Windows program is the game's side, Steam isn't.
        check(GameProcesses.windowsCompanion(7010, in: table), "a Windows game's helper in front: the game's side")
        check(GameProcesses.windowsCompanion(8000, in: table), "an Epic game's program")
        check(!GameProcesses.windowsCompanion(6100, in: table), "Steam's window (a question, its sign-in) is Steam's")
        check(!GameProcesses.windowsCompanion(6110, in: table), "nor its web helper")
        check(!GameProcesses.windowsCompanion(9000, in: table), "a Mac app is another app")
        check(!GameProcesses.windowsCompanion(401, in: table), "Nightforge isn't")
        check(!GameProcesses.windowsCompanion(4242, in: table), "a process gone meanwhile isn't")
        // Steam started the game, but the game didn't start Steam: Steam and the Wine session stay.
        for spared: pid_t in [1, 401, 6058, 6060, 6070, 6080, 6100, 6110, 900] {
            check(!(l4d2 + overcooked + nms).contains(spared), "\(spared) is spared")
        }

        // Control (Epic, 2.11.): its launcher starts the game by its bare name, and Wine starts every
        // program with launchd as its parent – once the launcher ended, the game counted as ended.
        // Its working folder is the game's (winecx's spawn_process).
        let control = #"\Epic Games\Control\"#
        let prefix = "/Users/tester/Library/Application Support/Nightforge/Prefix/drive_c/Program Files/Epic Games"
        func runs(_ command: String, _ cwd: String?, _ folder: String = control) -> Bool {
            GameProcesses.runsFrom([folder], command: command, cwd: cwd)
        }
        check(runs(#"C:\Program Files\Epic Games\Control\Control.exe -epicapp=Calluna"#, nil), "the launcher by its Windows path")
        check(runs("Control_DX11.exe -AUTH_LOGIN=unused -epicapp=Calluna", prefix + "/Control"), "the game by its bare name, in its folder")
        check(runs("Control_DX11.exe", prefix + "/Control/data"), "in a folder of the game's")
        check(runs("Control_DX11.exe", "/Volumes/T7/Nightforge Games/Epic Games/Control"), "on an external drive")
        check(!runs("Control_DX11.exe", prefix + "/Control Ultimate"), "not another game's folder that starts the same")
        check(!runs("Control_DX11.exe", "/Users/tester"), "not one elsewhere")
        check(!runs("Control_DX11.exe", nil), "not without a working folder")
        check(!runs(#"C:\windows\system32\start.exe /unix Control.exe"#, prefix + "/Control"), "not Windows' own programs")
        check(!runs(#"C:\Program Files (x86)\Steam\gameoverlayui.exe -pid 7000"#, prefix + "/Control"), "not Steam's")
        check(!runs("/bin/zsh", prefix + "/Control"), "not a Mac program in the folder")
        check(runs("Game.exe", "/Users/tester/Library/Application Support/Nightforge/Prefix/drive_c/Program Files (x86)/Steam/steamapps/common/Hades",
                   #"\steamapps\common\Hades\"#), "a Steam game too")
        check(GameProcesses.runsFrom(GameProcesses.gameFolders, command: "Control_DX11.exe", cwd: prefix + "/Control"),
              "any game's folder (Engine.windowsGameRunning)")
        let launched = [GameProcesses.Entry(pid: 6100, parent: 1, command: #"C:\Program Files (x86)\Steam\steam.exe -silent"#,
                                            cwd: "/Users/tester/Library/Application Support/Nightforge/Prefix/drive_c/Program Files (x86)/Steam"),
                        GameProcesses.Entry(pid: 7100, parent: 1, command: "Control_DX11.exe -AUTH_LOGIN=unused", cwd: prefix + "/Control"),
                        GameProcesses.Entry(pid: 7110, parent: 1, command: #"C:\windows\system32\conhost.exe"#, cwd: prefix + "/Control")]
        check(GameProcesses.targets(windows: control, mac: nil, in: launched, me: 401) == [7100], "the overlay and the curtain have the game")
        check(GameProcesses.running([control.lowercased(): "epic:Calluna"], in: launched) == ["epic:Calluna": 7100],
              "it counts as running once its launcher has gone")
        check(GameProcesses.running([control.lowercased(): "epic:Calluna"], in: Array(launched.prefix(1))).isEmpty, "gone when it's gone")
    }

    /// What the curtain waits for: a window of a game's size from one of the game's processes.
    /// A game's standing by the process list at hand (review N1): only a list asked for just now says it is gone;
    /// an old one (ps is down) says it runs for a game that was in it, and "not known" for one that wasn't.
    static func presence() {
        let marker = #"\steamapps\common\calluna\"#
        let folders = [marker: "steam.1"]
        let game = FakeProcesses.Row(pid: 4201, command: #"C:\Program Files (x86)\Steam\steamapps\common\Calluna\Calluna.exe"#)
        let other = FakeProcesses.Row(pid: 4202, command: #"C:\windows\system32\services.exe"#)
        defer { FakeProcesses.installEmpty() }
        func standing() -> GameProcesses.Presence { GameProcesses.presence(of: "steam.1", folders: folders) }

        FakeProcesses.install { [other, game] }
        check(standing() == .running(4201), "a list asked for just now with the game: it runs")
        FakeProcesses.install { [other] }
        check(standing() == .gone, "… without it: gone")
        FakeProcesses.installEmpty()
        check(standing() == .gone, "… an empty one: gone")
        FakeProcesses.installOld { [other, game] }
        check(standing() == .running(4201), "an old list (ps is down) with the game: it ran, so it runs")
        FakeProcesses.installOld { [other] }
        check(standing() == .unknown && standing().mayBeRunning,
              "an old list without it: not known – the game may have started after the list was made")
        FakeProcesses.installDown()
        check(standing() == .unknown && standing().mayBeRunning, "no list at all: not known")
        check(!GameProcesses.Presence.gone.mayBeRunning, "only gone is not running")

        // The curtain's look: an old list that doesn't show the game decides nothing (the !seenOnce case).
        func look() -> GameProcesses.CurtainLook? { GameProcesses.curtainLook(marker: marker, folder: nil, front: nil) }
        FakeProcesses.install { [other] }
        check(look() == GameProcesses.CurtainLook(pids: [], companion: false, askers: []), "the curtain: a list just asked for, no game – an empty look")
        FakeProcesses.installOld { [other] }
        check(look() == nil, "the curtain: an old list without the game – nothing decided")
        FakeProcesses.installOld { [other, game] }
        check(look()?.pids == [4201], "the curtain: an old list with the game – it is there")
        FakeProcesses.installDown()
        check(look() == nil, "the curtain: no list – nothing decided")

        // One look is one list (review N4): the game's processes and macOS's askers come from it together.
        let asker = FakeProcesses.Row(pid: 4210, command: "/System/Library/CoreServices/UserNotificationCenter.app/Contents/MacOS/UserNotificationCenter")
        var asked = 0
        FakeProcesses.install {
            asked += 1
            return [other, game, asker]
        }
        let both = look()
        check(asked == 1, "the curtain's look asks for the process list once (\(asked) times)")
        check(both?.pids == [4201] && both?.askers == [4210], "… and has the game's processes and macOS's asker from it")
    }

    /// The first-seconds watch (review N1): a look without an answer counts for neither side.
    static func firstSeconds() {
        typealias Verdict = FirstSecondsWatch.Verdict
        func run(_ looks: [GameProcesses.Presence]) -> (Verdict?, FirstSecondsWatch) {
            var watch = FirstSecondsWatch()
            for look in looks {
                if let verdict = watch.look(look) { return (verdict, watch) }
            }
            return (nil, watch)
        }
        let running = GameProcesses.Presence.running(1), gone = GameProcesses.Presence.gone, unknown = GameProcesses.Presence.unknown

        check(run([running] + Array(repeating: gone, count: 9)).0 == nil, "gone for nine looks: not yet")
        check(run([running] + Array(repeating: gone, count: 10)).0 == .ended, "gone for ten looks in a row: ended")
        check(run([running, gone, gone, gone, running] + Array(repeating: gone, count: 9)).0 == nil, "a gap of a launcher handing over: not ended")
        check(run(Array(repeating: gone, count: 3) + Array(repeating: unknown, count: 5) + Array(repeating: gone, count: 7)).0 == .ended,
              "looks without an answer between don't reset the absence: ten gone in all")
        check(run(Array(repeating: unknown, count: 29)).0 == nil && run(Array(repeating: unknown, count: 30)).0 == .unknown,
              "thirty looks without an answer: unknown, not ended")
        check(run([running, gone, gone, gone] + Array(repeating: unknown, count: 30)).0 == .unknown,
              "an absence that began, then no answer: unknown – not that it ended")

        // At the end of the window: seen running and not gone since → survived; otherwise nothing is known.
        check(run([unknown, unknown, running, unknown]).1.verdictAtEnd == .survived, "seen running, then a blind look: survived")
        check(run(Array(repeating: unknown, count: 20)).1.verdictAtEnd == .unknown, "never an answer: unknown, not survived")
        check(FirstSecondsWatch().verdictAtEnd == .unknown, "no look at all: unknown")

        // Whether the watch goes on: the window, then an absence that is under way.
        var watch = FirstSecondsWatch()
        check(watch.continues(after: 5) && !watch.continues(after: LaunchHealth.failureWindow), "the window, then it ends")
        _ = watch.look(running)
        _ = watch.look(gone)
        check(watch.continues(after: LaunchHealth.failureWindow + 5), "an absence that began goes on past the window")
        for _ in 0..<8 { _ = watch.look(gone) }
        check(watch.continues(after: LaunchHealth.failureWindow + 5), "… until it has lasted ten looks")
        check(watch.look(gone) == .ended && !watch.continues(after: LaunchHealth.failureWindow + 5), "ten looks: over")
    }

    /// Steam's first-start setup in a game's folder (SteamSetup) isn't the game: Batman: Arkham Asylum on 12./13.12.2026 ran
    /// only Steam's DXSETUP.exe and its infinst.exe, which counted as the game (the process table masked from that evening's log).
    static func steamSetup() {
        let marker = #"\steamapps\common\Batman Arkham Asylum GOTY\"#
        let folders = [marker.lowercased(): "steam.35140"]
        let windowsGame = #"Z:\Volumes\Drive\Nightforge Games\steamapps\common\Batman Arkham Asylum GOTY\"#
        let macGame = "/Volumes/Drive/Nightforge Games/steamapps/common/Batman Arkham Asylum GOTY"
        func entry(_ pid: pid_t, _ command: String, parent: pid_t = 1, cwd: String? = nil) -> GameProcesses.Entry {
            GameProcesses.Entry(pid: pid, parent: parent, command: command, cwd: cwd)
        }
        let steam = entry(300, #"C:\Program Files (x86)\Steam\steam.exe -silent -nofriendsui"#)
        let dxsetup = entry(2020, windowsGame + #"redist\DirectX\DXSETUP.exe /silent"#, parent: 300, cwd: macGame + "/redist/DirectX")
        let infinst = entry(2069, #"C:\users\player\AppData\Local\Temp\DX1234.tmp\infinst.exe /s"#, cwd: macGame + "/redist/DirectX")
        let regsvr = entry(2070, #"C:\windows\system32\regsvr32.exe /s xactengine3_7.dll"#, cwd: macGame + "/redist/DirectX")
        let launcher = entry(332, windowsGame + #"Binaries\BmLauncher.exe"#, parent: 300, cwd: macGame + "/Binaries")
        let game = entry(2400, windowsGame + #"Binaries\ShippingPC-BmGame.exe"#, cwd: macGame + "/Binaries")
        let setupOnly = [steam, dxsetup, infinst, regsvr]

        // Which programs: names no game has, folders past the game's own.
        let names = ["DXSETUP.exe", "infinst.exe", "dxwebsetup.exe", "oalinst.exe", "vcredist_x64.exe", "vcredist2010_x86.exe", "VC_redist.x64.exe",
                     "dotNetFx40_Full_x86_x64.exe", "NDP472-KB4054530-x86-x64-AllOS-ENU.exe", "PhysX_9.13.0604_SystemSoftware.exe",
                     "UE4PrereqSetup_x64.exe", "UEPrereqSetup_x64.exe"]
        for name in names {
            check(SteamSetup.isSetup(command: windowsGame + name, marker: marker), "\(name) in the game's folder is Steam's setup")
            check(SteamSetup.isSetup(command: name + " /q", cwd: "/tmp", marker: marker), "\(name) by its bare name too")
        }
        check(SteamSetup.isSetup(command: #"C:\windows\system32\msiexec.exe /i "# + windowsGame + #"_CommonRedist\XNA\4.0\xnafx40_redist.msi /q"#,
                                 marker: marker), "Windows' installer with a package of the game's (XNA)")
        for path in [#"_CommonRedist\DirectX\Jun2010\Installer.exe"#, #"redist\Something.exe"#, #"__Installer\Touchup.exe"#] {
            check(SteamSetup.isSetup(command: windowsGame + path, marker: marker), "\(path): a folder of redistributables in the game's")
        }
        check(SteamSetup.isSetup(command: "Installer.exe", cwd: macGame + "/_CommonRedist/XNA", marker: marker),
              "started by its bare name in such a folder: by its working folder")
        // What stays the game's: a program called "setup", a game folder or drive called "Redist", anything else.
        let theSetup = #"\steamapps\common\The Setup\"#
        let setupGame = #"C:\Program Files (x86)\Steam\steamapps\common\The Setup\Setup.exe"#
        check(!SteamSetup.isSetup(command: setupGame, marker: theSetup), "a game whose program is called Setup.exe stays the game")
        check(!SteamSetup.isSetup(command: #"C:\Program Files (x86)\Steam\steamapps\common\The Setup\SetupGame.exe"#, marker: theSetup),
              "… and one with setup in its name")
        check(!SteamSetup.isSetup(command: #"C:\Program Files (x86)\Steam\steamapps\common\Redist\Redist.exe"#, marker: #"\steamapps\common\Redist\"#),
              "a game folder called Redist")
        check(!SteamSetup.isSetup(command: #"Z:\Volumes\Redist\Nightforge Games\steamapps\common\Batman Arkham Asylum GOTY\Binaries\BmLauncher.exe"#,
                                  marker: marker), "a drive called Redist says nothing")
        check(!SteamSetup.isSetup(command: "ShippingPC-BmGame.exe", cwd: macGame + "/Binaries", marker: marker), "the game by its bare name")
        for name in ["ndpcontrol.exe", "PhysXDemo.exe", "vcrun.exe", "Installer.exe", "Setup.exe", "redist.exe"] {
            check(!SteamSetup.isSetupName(name), "\(name): not a redistributable by its name alone")
        }
        check(!SteamSetup.isSetup(command: #"C:\Program Files (x86)\Ubisoft\Ubisoft Game Launcher\upc.exe"#, marker: marker)
              && Starters.family(ofCommand: dxsetup.command) == nil, "another company's launcher is no setup, nor the setup a launcher")

        // DXSETUP and infinst, no process of the game's: it waits, it doesn't run.
        check(GameProcesses.running(folders, in: setupOnly).isEmpty, "Steam's setup alone: the game isn't running")
        check(GameProcesses.settingUp(folders, in: setupOnly) == ["steam.35140": 2020], "… its setup runs: DXSETUP")
        let all = Set(GameProcesses.targets(windows: marker, mac: nil, in: setupOnly, me: 401))
        check(all == [2020, 2069], "Quit Game still ends the setup: DXSETUP and infinst, not regsvr32 (Windows') nor Steam (\(all.sorted()))")
        check(GameProcesses.setup(among: all, marker: marker, in: setupOnly) == all, "… all of it Steam's setup")
        if let look = GameProcesses.curtainLook(marker: marker, folder: nil, front: nil, in: .fresh(setupOnly)) {
            check(look.pids.isEmpty && look.setup == [2020, 2069], "the curtain: no process of the game's, the setup's two (\(look.pids), \(look.setup))")
        } else {
            check(false, "the curtain has a look")
        }
        FakeProcesses.install { [FakeProcesses.Row(pid: 300, command: steam.command), FakeProcesses.Row(pid: 2020, command: dxsetup.command)] }
        check(GameProcesses.presence(of: "steam.35140", folders: folders) == .settingUp(2020), "where it stands: setting up")
        check(GameProcesses.presence(of: "steam.35140", folders: folders).mayBeRunning, "… which may still bring the game: not gone")
        FakeProcesses.install { [FakeProcesses.Row(pid: 300, command: steam.command)] }
        check(GameProcesses.presence(of: "steam.35140", folders: folders) == .gone, "the setup over, no game: gone")
        FakeProcesses.installEmpty()

        // Then the game's launcher and the game: they are the game's processes, the setup beside them still isn't.
        check(GameProcesses.running(folders, in: setupOnly + [launcher]) == ["steam.35140": 332], "BmLauncher.exe: the game runs")
        check(GameProcesses.running(folders, in: [steam, dxsetup, game]) == ["steam.35140": 2400],
              "ShippingPC-BmGame.exe is the game's process, DXSETUP listed before it or not")
        if let look = GameProcesses.curtainLook(marker: marker, folder: nil, front: nil, in: .fresh([steam, dxsetup, infinst, game])) {
            check(look.pids == [2400] && look.setup == [2020, 2069], "the curtain judges the game's own, the setup aside (\(look.pids))")
        }
        // A crash reporter's window is no picture (God of War Ragnarök, 23.12.2026: 878×421, the curtain sank for it).
        for command in [#"Z:\Volumes\Games\Nightforge Games\steamapps\common\God of War Ragnarok\crs-handler.exe"#, #".\crs-handler.exe --database=.crashdata"#,
                        #"C:\Games\X\Engine\Binaries\Win64\CrashReportClient.exe" -Unattended"#, "UnityCrashHandler64.exe --attach 332"] {
            check(GameProcesses.isCrashReporter(command), "a crash reporter: \(command)")
        }
        for command in [#"C:\Games\CrashBandicootNSaneTrilogy.exe"#, #"C:\Games\crs-handler.exe files\Game.exe"#.replacingOccurrences(of: ".exe files", with: " files"),
                        "GoWR.exe", "", "crashreportclient"] {
            check(!GameProcesses.isCrashReporter(command), "none: \(command)")
        }

        // A built-in browser's helper isn't the game: REANIMAL's stayed behind after the quit, "running" for good (23.12.2026).
        // As ps showed it, with the game's folder only in its working folder.
        let reanimal = #"\steamapps\common\REANIMAL\"#, reanimalHome = "/Volumes/Games/Nightforge Games/steamapps/common/REANIMAL/Everholm/Binaries/Win64"
        let browser = "Z:/Volumes/Games/Nightforge Games/steamapps/common/REANIMAL/Engine/Binaries/Win64/EpicWebHelper.exe"
        let reanimalGame = GameProcesses.Entry(pid: 7000, parent: 1, command: #"Z:\Volumes\Games\Nightforge Games\steamapps\common\REANIMAL\Everholm\Binaries\Win64\REANIMAL.exe"#, cwd: reanimalHome)
        let web = GameProcesses.Entry(pid: 7001, parent: 1, command: browser + " --lang=en", cwd: reanimalHome)
        let gpu = GameProcesses.Entry(pid: 7002, parent: 1, command: browser + " --type=gpu-process --field-trial-handle=2052", cwd: reanimalHome)
        check(GameProcesses.isBrowserHelper(gpu.command) && !GameProcesses.isBrowserHelper(web.command) && !GameProcesses.isBrowserHelper("game --type=x"),
              "the browser's helper by its --type")
        check(GameProcesses.running([reanimal: "r"], in: [gpu]).isEmpty, "the helper alone: the game has ended")
        // What tells of a process alone is asked once for it, not for each game (24.12.2026): the answers stay the same.
        check(GameProcesses.isWindows("Control_DX11.EXE -a") && GameProcesses.isWindows(#"C:\a.exe"#), "a Windows program, in any case")
        check(!GameProcesses.isWindows("") && !GameProcesses.isWindows(".ex") && !GameProcesses.isWindows("/usr/bin/executor.e xe"), "none")
        let onMac = "/users/x/steam/steamapps/common/valheim/"
        let mixed = [GameProcesses.Entry(pid: 1, parent: 0, command: "/bin/sh /Users/x/Steam/steamapps/common/Valheim/run.sh"),
                     GameProcesses.Entry(pid: 2, parent: 1, command: "/Users/x/Steam/steamapps/common/Valheim/UnityCrashHandler"),
                     GameProcesses.Entry(pid: 3, parent: 1, command: "/Users/x/Steam/steamapps/common/Valheim/valheim.app/Contents/MacOS/Valheim -a.exe"),
                     GameProcesses.Entry(pid: 4, parent: 1, command: "/Users/x/Steam/steamapps/common/Valheim/valheim.app/Contents/MacOS/Valheim"), gpu, reanimalGame]
        check(GameProcesses.running([onMac: "v", reanimal: "r"], in: mixed) == ["v": 3, "r": 7000],
              "Mac and Windows games in one look: each its own first process, neither a script, a crash handler nor a helper")
        check(GameProcesses.running([reanimal: "r"], in: [gpu, reanimalGame]) == ["r": 7000], "beside the game: the game's own process")
        check(GameProcesses.targets(windows: reanimal, mac: nil, in: [reanimalGame, web, gpu], me: 401) == [7000, 7001, 7002], "a quit ends all of them")
        // The quit: the helper that came while the others went is ended as well, and nothing is asked again once all are gone.
        var tables = [[reanimalGame, web, gpu], [GameProcesses.Entry(pid: 7003, parent: 1, command: gpu.command, cwd: reanimalHome)], []]
        var endedPids: [[pid_t]] = []
        GameProcesses.endGame(windows: reanimal, mac: nil, table: { tables.isEmpty ? [reanimalGame] : tables.removeFirst() }, end: { endedPids.append($0) })
        check(endedPids == [[7000, 7001, 7002], [7003]], "ended: \(endedPids)")
        let over = Date()
        check(GameProcesses.leftBehind(windows: reanimal, before: over, in: [web, gpu], started: { _ in over.addingTimeInterval(-60) }) == [7002],
              "left behind by a game that ended by itself: the helper, no program of its own")
        check(GameProcesses.leftBehind(windows: reanimal, before: over, in: [gpu], started: { _ in over.addingTimeInterval(1) }).isEmpty,
              "one of the next start's stays")
        // Nightforge's own starter (GameStarter) names the game's program and has its working folder: neither the game nor its picture.
        let starter = GameProcesses.Entry(pid: 7010, parent: 1, command: #"C:\Program Files\Nightforge\game-start.exe SteamDeck=1 -- "# + reanimalGame.command, cwd: reanimalHome)
        check(GameProcesses.running([reanimal: "r"], in: [starter]).isEmpty && GameProcesses.targets(windows: reanimal, mac: nil, in: [starter, reanimalGame], me: 401) == [7000],
              "the starter isn't the game")
        let reporter = entry(2500, #"\steamapps\common\Batman\crs-handler.exe"#, parent: 2400)
        if let marked = marker as String?, let look = GameProcesses.curtainLook(marker: marked, folder: nil, front: nil,
                                                                              in: .fresh([steam, game, entry(2500, "C:" + marked + "crs-handler.exe", parent: 2400)])) {
            check(look.pids == [2400, 2500] && look.reporters == [2500], "the game's side, known as its reporter (\(look.pids), \(look.reporters))")
        }
        check(GameProcesses.reporters(among: [2500], in: [reporter]) == [2500] && GameProcesses.reporters(among: [2400], in: [reporter]).isEmpty, "only among the game's")
        let theSetupRuns = [steam, entry(5000, setupGame, parent: 300)]
        check(GameProcesses.running([theSetup.lowercased(): "steam.1"], in: theSetupRuns) == ["steam.1": 5000]
              && GameProcesses.settingUp([theSetup.lowercased(): "steam.1"], in: theSetupRuns).isEmpty, "the game called Setup runs, it isn't set up")

        // The first seconds: the setup's looks are neither the game there nor gone, and its time isn't the game's.
        typealias Verdict = FirstSecondsWatch.Verdict
        let setup = GameProcesses.Presence.settingUp(2020), running = GameProcesses.Presence.running(2400), gone = GameProcesses.Presence.gone
        var watch = FirstSecondsWatch()
        var verdicts: [Verdict] = []
        for _ in 0..<150 { if let verdict = watch.look(setup) { verdicts.append(verdict) } }
        check(verdicts.isEmpty, "two and a half minutes of setup: no verdict")
        check(watch.continues(after: 150 + LaunchHealth.failureWindow - 1) && !watch.continues(after: 150 + LaunchHealth.failureWindow),
              "the window counts without the setup's time")
        _ = watch.look(running)
        check(watch.verdictAtEnd == .survived, "the game after it, still there at the window's end: survived")
        var after = FirstSecondsWatch()
        for _ in 0..<60 { _ = after.look(setup) }
        for _ in 0..<9 { _ = after.look(gone) }
        check(after.look(gone) == .ended, "the setup over and no game for ten looks: ended, as before")
        var long = FirstSecondsWatch()
        for _ in 0..<Int(SteamSetup.patience) + 100 { _ = long.look(setup) }
        check(!long.continues(after: SteamSetup.patience + 100 + LaunchHealth.failureWindow) && long.verdictAtEnd == .unknown,
              "past the setup's patience the watch ends, learning nothing")
        var gap = FirstSecondsWatch()
        for look in [running, gone, gone, setup, setup] + Array(repeating: gone, count: 9) { _ = gap.look(look) }
        check(gap.absentLooks == 9, "the setup between ends an absence that had begun")

        // The way out while it runs: B from half a minute on, named after a minute and a half, never a question by itself.
        func look(waited: TimeInterval, runs: Bool = false) -> CurtainEscape.Look {
            CurtainEscape.Look(gameRuns: runs, startGoesOn: true, waited: waited, settingUp: true)
        }
        check(CurtainEscape.reason(look(waited: CurtainEscape.openAfter - 1)) == nil, "its first half minute: nothing to offer yet")
        check(CurtainEscape.reason(look(waited: CurtainEscape.openAfter)) == .settingUp, "then B leads back")
        check(CurtainEscape.Reason.settingUp.atOnce, "… at once: the setup runs on, the game it brings is followed")
        check(!CurtainEscape.asks(look(waited: 3600)), "an hour of setup never asks by itself")
        check(CurtainEscape.reason(look(waited: 600, runs: true)) == nil, "the game's own process there: B is the game's")
        check(!CurtainEscape.tipShows(.settingUp, waited: CurtainEscape.tipAfter - 1) && CurtainEscape.tipShows(.settingUp, waited: CurtainEscape.tipAfter),
              "the curtain names it only after a minute and a half, as any start that takes its time")
        check(CurtainEscape.tip(.settingUp, pad: nil).text == L10n.t("Esc takes you back to Nightforge"), "the words there are: no new line")
        // Its line on the Play button and the curtain's one sentence are those of setting a game up.
        check(LaunchPhase.settingUp.curtainTitle == nil && LaunchPhase.settingUp.onlyTheFirstTime && LibraryModel.phaseExplainsWait(.settingUp),
              "no line of its own on the curtain, the first time's sentence after a minute")
    }

    static func windows() {
        func window(_ pid: Int32, _ width: Double, _ height: Double, layer: Int = 0, alpha: Double = 1, number: Int = 1) -> [String: Any] {
            [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: layer),
             kCGWindowAlpha as String: NSNumber(value: alpha), kCGWindowNumber as String: NSNumber(value: number),
             kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": width, "Height": height] as [String: Any]]
        }
        let game: Set<pid_t> = [7000, 7010]
        check(GameProcesses.showsWindow([window(7000, 1920, 1080)], pids: game), "the game's full-screen window")
        check(GameProcesses.showsWindow([window(7010, 1280, 720)], pids: game), "a window of one of its processes")
        check(!GameProcesses.showsWindow([window(7000, 480, 270)], pids: game), "a splash or a launcher's dialog doesn't count")
        check(!GameProcesses.showsWindow([window(401, 1920, 1080)], pids: game), "Nightforge's own (or Steam's) window doesn't count")
        check(!GameProcesses.showsWindow([window(7000, 1920, 1080, alpha: 0)], pids: game), "an invisible window doesn't count")
        check(!GameProcesses.showsWindow([], pids: game), "nothing on screen yet")
        check(!GameProcesses.showsWindow([window(7000, 1920, 1080)], pids: []), "no processes, no window")

        // Overwatch, 8.11. 13:40: only the captured display's black shield on screen, the real window
        // hidden. Every run with a picture had a window above it (L…630, Control L…629).
        let blackShield = Int(CGShieldingWindowLevel())
        check(!GameProcesses.showsWindow([window(7000, 1512, 982, layer: blackShield)], pids: game), "the black shield alone is no picture")
        check(GameProcesses.onlyShield([window(7000, 1512, 982, layer: blackShield)], pids: game), "… and is told apart from no window at all")
        check(GameProcesses.showsWindow([window(7000, 1512, 982, layer: blackShield + 2), window(7000, 1512, 982, layer: blackShield)], pids: game),
              "the game's window over its shield is the picture (Overwatch 13:55)")
        check(GameProcesses.showsWindow([window(7000, 3024, 1964, layer: blackShield + 1), window(7000, 1920, 1200, layer: blackShield)], pids: game),
              "… one level over it too (Control)")
        check(!GameProcesses.onlyShield([window(7000, 1512, 982, layer: blackShield + 2), window(7000, 1512, 982, layer: blackShield)], pids: game),
              "a picture over the shield isn't only a shield")
        check(!GameProcesses.onlyShield([window(401, 1512, 982, layer: blackShield)], pids: game), "another program's shield says nothing of this game")
        check(!GameProcesses.onlyShield([], pids: game), "nothing on screen: no shield either")

        // The page keeps to the screen when a game changes the mode under it.
        let small = CGRect(x: 0, y: 0, width: 1512, height: 982), big = CGRect(x: 0, y: 0, width: 1920, height: 1200)
        // Kingdom Come (23.12.2026) goes to 960×600 and back within 63 ms. AppKit moves a window with the screen's lower edge,
        // a moment late: whatever the order, the page covers the screen as it was and as it is, without having followed.
        let modes = [CGSize(width: 960, height: 600), small.size, big.size, CGSize(width: 1280, height: 720), CGSize(width: 3840, height: 2160)]
        // AppKit is at a mode of before (`last`): not moved back since, or put back and moved once more by the way from there.
        let covers = modes.allSatisfy { from in modes.allSatisfy { to in modes.allSatisfy { last in
            let page = GameBackdrop.spread(over: CGRect(origin: .zero, size: from), others: []), now = CGRect(origin: .zero, size: to)
            return [0, last.height - from.height, to.height - last.height].allSatisfy { page.offsetBy(dx: 0, dy: $0).contains(now) }
        } } }
        check(covers, "from any mode to any other, moved by AppKit or not yet: the page covers all of the screen")
        let beside = CGRect(x: 1512, y: 0, width: 1920, height: 1080), above = CGRect(x: 0, y: -1080, width: 1920, height: 1080)
        let far = GameBackdrop.beyond
        func reach(_ others: [CGRect]) -> [CGFloat] {  // how far beyond the screen: left, above, right, below
            let page = GameBackdrop.spread(over: small, others: others)
            return [small.minX - page.minX, small.minY - page.minY, page.maxX - small.maxX, page.maxY - small.maxY]
        }
        let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080), below = CGRect(x: 0, y: 982, width: 1920, height: 1080)
        check(reach([]) == [far, far, far, far], "alone: on every side")
        check(reach([beside]) == [far, far, 0, far], "a TV beside it: not to that side")
        check(reach([above]) == [far, 0, far, far], "one above it: still below, where AppKit's shift lays the desktop bare")
        check(reach([below]) == [far, far, far, 0], "one below it: not there")
        check(reach([beside, above]) == [far, 0, 0, far], "beside and above: the other side and below")
        check(reach([left, beside, above, below]) == [0, 0, 0, 0], "on every side: as large as the screen")
        let corner = CGRect(x: 1512, y: 982, width: 1920, height: 1080)
        check(!GameBackdrop.spread(over: small, others: [corner]).intersects(corner) && reach([corner])[3] == far, "one at its corner: below it, not onto that one")
        // As measured on 23.12.2026: 960×600 and back, the page 382 points too high for a moment.
        for others in [[], [beside], [above], [left], [left, beside], [beside, above], [left, beside, above]] {
            check(GameBackdrop.spread(over: small, others: others).offsetBy(dx: 0, dy: 600 - 982).contains(small), "Kingdom Come with \(others.count) more displays: covered")
        }
        // Whatever stands around it: the page has all of its screen and nothing of another.
        for mask in 0..<32 {
            let others = [left, beside, above, below, corner].enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element)
            let page = GameBackdrop.spread(over: small, others: others)
            check(page.contains(small) && !others.contains { $0.intersects(page) }, "displays \(mask): its screen, and no other")
        }
        // The window server's place for an AppKit origin, at the main display's height AppKit knows of.
        func stands(_ origin: CGPoint, height: CGFloat, known: CGFloat) -> CGPoint { CGPoint(x: origin.x, y: known - origin.y - height) }
        let page = GameBackdrop.spread(over: small, others: []), put = GameBackdrop.appKitFrame(bounds: page, mainHeight: 982).origin
        check(GameBackdrop.back(put, standing: page.origin, page: page.origin) == nil, "where it was put: left alone")
        for known: CGFloat in [600, 720, 1080, 2160] {
            let moved = stands(put, height: page.height, known: known)
            let back = GameBackdrop.back(put, standing: moved, page: page.origin)
            check(back.map { stands($0, height: page.height, known: known) } == page.origin, "AppKit at a height of \(Int(known)): back in one move")
        }
        check(GameBackdrop.back(CGPoint(x: 5, y: 7), standing: CGPoint(x: 30, y: 0), page: .zero) == CGPoint(x: -25, y: 7), "moved to the side")
        check(GameBackdrop.part(of: GameBackdrop.spread(over: beside, others: [small]), over: beside) == CGRect(x: 0, y: far, width: 1920, height: 1080),
              "what's on it is laid out where the screen is")
        check(GameBackdrop.waits(for: modes[0], laidOut: small.size), "less of it shows: its content waits a moment, the game may only try the mode")
        check(!GameBackdrop.waits(for: small.size, laidOut: modes[0]) && !GameBackdrop.waits(for: big.size, laidOut: big.size), "more of it, or the same: at once")
        check(GameBackdrop.holdsInFront(raised: true, underQuestion: false), "up: kept in front while a Space comes")
        check(!GameBackdrop.holdsInFront(raised: true, underQuestion: true), "under a question it stays under it")
        check(!GameBackdrop.holdsInFront(raised: false, underQuestion: false), "down: never in front of the game")
        check(LibraryModel.startWentWrong(message: "Steam couldn't start it", hint: nil, failed: false), "a real error: the curtain goes")
        check(LibraryModel.startWentWrong(message: nil, hint: nil, failed: true), "a start that failed: the curtain goes")
        check(!LibraryModel.startWentWrong(message: "It starts anyway", hint: "It starts anyway", failed: false), "a word to the player: the curtain stays")
        // REANIMAL 22.12.2026 still showed Far Cry 3's "Ubisoft Connect wurde beendet".
        let farCry = (game: "steam:220240", text: "Ubisoft Connect closed")
        check(LibraryModel.staleMessage("Ubisoft Connect closed", owner: farCry, starting: "steam:1"), "another game starts: its word of the game before goes")
        check(!LibraryModel.staleMessage("Ubisoft Connect closed", owner: farCry, starting: "steam:220240"), "the same game: the word stays until its start")
        check(!LibraryModel.staleMessage("Not enough space", owner: farCry, starting: "steam:1"), "a message of no game (or another text) stays")
        check(!LibraryModel.staleMessage(nil, owner: farCry, starting: "steam:1") && !LibraryModel.staleMessage("x", owner: nil, starting: "steam:1"), "nothing to take away")
        check(LibraryModel.startWentWrong(message: "Steam couldn't start it", hint: "It starts anyway", failed: false), "an error after a word: the curtain goes")
        check(!LibraryModel.startWentWrong(message: nil, hint: "It starts anyway", failed: false), "the word read and gone: nothing")
        check([10, 30].allSatisfy(GameBackdrop.asksFrontAgain) && !GameBackdrop.asksFrontAgain(look: 0) && !GameBackdrop.asksFrontAgain(look: 11),
              "the front asked for again twice on the way back, not at every look")
        // ABZU's mode on a 1512×982 Mac: the page's frame from the display itself, before NSScreen knows.
        check(GameBackdrop.appKitFrame(bounds: CGRect(x: 0, y: 0, width: 1920, height: 1200), mainHeight: 1200) == CGRect(x: 0, y: 0, width: 1920, height: 1200),
              "the main display in a new mode: all of it")
        check(GameBackdrop.appKitFrame(bounds: CGRect(x: 1512, y: 100, width: 3840, height: 2160), mainHeight: 982) == CGRect(x: 1512, y: -1278, width: 3840, height: 2160),
              "a TV beside it, its top 100 lower: y turned at the main display's height")

        // The overlay over ABZU (DXMT, macOS's Game Mode on, 3.11.): opened, never seen – behind the
        // game's window – and the game frozen under it. The panel goes above whatever covers the
        // screen, a game's window or a captured display's shield, not Nightforge's own curtain; the
        // game pauses only once nothing lies in front of the panel and macOS counts it as visible.
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let abzu = window(7000, 1512, 982, layer: 27, number: 50)
        let curtain = window(getpid(), 1512, 982, layer: 999, number: 40)
        let menuBar = window(300, 1512, 33, layer: 24, number: 41)
        check(GameProcesses.coverLevel([curtain, menuBar, abzu, window(7010, 300, 200, layer: 3, number: 51)], screen: screen, except: getpid()) == 27,
              "what covers the screen: ABZU's L27 – not the curtain, the menu bar or a small window")
        check(GameProcesses.coverLevel([menuBar], screen: screen, except: getpid()) == nil, "nothing covering it: none")
        let shield = Int(CGShieldingWindowLevel())
        check(GameProcesses.coverLevel([window(88, 1512, 982, layer: shield, number: 3), abzu], screen: screen, except: getpid()) == shield,
              "a captured display's shield")
        let screenSaver = Int(CGWindowLevelForKey(.screenSaverWindow))
        check(GameOverlay.panelLevel(coverLevel: 27) == screenSaver && GameOverlay.panelLevel(coverLevel: nil) == screenSaver,
              "a game below the screen saver's level: the panel at that level, over the curtain")
        check(GameOverlay.panelLevel(coverLevel: 2000) == 2001 && GameOverlay.panelLevel(coverLevel: shield) == shield + 1,
              "higher than that: the panel just above it, over a shield too")
        let panel = window(401, 1512, 982, layer: screenSaver, number: 99)
        check(GameProcesses.covering([panel, abzu], window: 99)?.isEmpty == true, "the panel first: nothing in front of it")
        check(GameProcesses.covering([menuBar, panel, abzu], window: 99)?.isEmpty == true, "the menu bar over it doesn't count")
        check(GameProcesses.covering([abzu, panel], window: 99).map { $0.count } == 1, "ABZU's window before it: in front of it")
        check(GameProcesses.covering([abzu], window: 99) == nil, "not on the Space shown at all")
        check(GameProcesses.describe([window(7000, 1512, 982, layer: 27)]).hasSuffix(" L27 1512×982"), "named in wine.log with level and size")
        check(GameOverlay.raisedLevel(screenSaver, covering: [window(7000, 1512, 982, layer: 2500)]) == 2501,
              "the second try: above what lay in front of it")
        check(GameOverlay.raisedLevel(screenSaver, covering: [abzu]) == screenSaver && GameOverlay.raisedLevel(screenSaver, covering: []) == screenSaver,
              "never lower than it was")
        // ABZU switched the MacBook to 1920×1200 after its start (4.11.): the panel takes the display's frame as
        // it is when it opens, in AppKit's terms – not 1512×982 from before.
        check(GameOverlay.appKitFrame(CGRect(x: 0, y: 0, width: 1920, height: 1200), primaryHeight: 1200) == NSRect(x: 0, y: 0, width: 1920, height: 1200),
              "the main display in its new mode")
        check(GameOverlay.appKitFrame(CGRect(x: 1920, y: 0, width: 2560, height: 1440), primaryHeight: 1200) == NSRect(x: 1920, y: -240, width: 2560, height: 1440),
              "a taller display beside it reaches below the main one's bottom")
        check(GameProcesses.display(of: [], pids: game) == nil, "no window of the game's: the screen it was given")
        check(GameOverlay.shows(inFront: true, occlusionVisible: true), "in front and visible: the game pauses")
        check(!GameOverlay.shows(inFront: true, occlusionVisible: false) && !GameOverlay.shows(inFront: false, occlusionVisible: true),
              "either missing: raised once more, then the game runs on and the panel goes")

        // A window that asks something: Black Myth: Wukong's driver warning lay under the curtain (1.11.).
        check(GameProcesses.question([window(7000, 380, 330, number: 88)], pids: game) == 88, "the driver warning: its window")
        check(GameProcesses.reportWindow([window(1, 1920, 1080, number: 5), window(7000, 878, 421, number: 88)], reporters: [7000]) == 88
              && GameProcesses.reportWindow([window(7000, 878, 421, number: 88)], reporters: []) == nil
              && GameProcesses.reportWindow([window(7000, 120, 30, number: 89)], reporters: [7000]) == nil, "a crash reporter's window, as large as a small picture")
        check(GameProcesses.questionWindow([window(7000, 601, 201, number: 87)], pids: game).map { $0.number == 87 && $0.size == CGSize(width: 601, height: 201) } == true,
              "with its size")
        check(GameProcesses.question([window(7010, 800, 300, number: 89)], pids: game) == 89, "a wide, low launcher question")
        check(GameProcesses.question([window(7000, 1920, 1080)], pids: game) == nil, "a picture asks nothing")
        check(GameProcesses.question([window(7000, 120, 60)], pids: game) == nil, "a sliver (a hidden helper window) doesn't")
        check(GameProcesses.question([window(7000, 380, 330, layer: 3, number: 92)], pids: game) == 92,
              "a topmost one, which Wine lifts to the floating level (the warning over Nightforge's page, 1.11.)")
        check(GameProcesses.question([window(7000, 286, 251, layer: 21, number: 93)], pids: game) == 93,
              "winecx's level for a topmost window, just above the Dock (Wukong's driver warning in the game tests, 2.11.)")
        check(GameProcesses.question([window(7000, 286, 251, layer: 20)], pids: game) == nil
              && GameProcesses.question([window(7000, 286, 251, layer: 19)], pids: game) == nil, "the Dock's and utility levels aren't Wine's")
        check(GameProcesses.question([window(7000, 1512, 982, layer: 21)], pids: game) == nil
              && GameProcesses.question([window(7000, 3024, 1964, layer: 26)], pids: game) == nil
              && GameProcesses.question([window(7000, 800, 400, layer: 27)], pids: game) == nil,
              "a full-screen window high up – topmost, or winecx's level for full screen – is a picture, not a question")
        check(GameProcesses.question([window(7000, 380, 330, layer: 101)], pids: game) == nil, "a menu doesn't")
        check(GameProcesses.question([window(7000, 380, 330, layer: -20)], pids: game) == nil, "nor one below the windows")
        check(GameProcesses.question([window(7000, 380, 330, alpha: 0)], pids: game) == nil, "an invisible one doesn't")
        check(GameProcesses.question([window(401, 380, 330)], pids: game) == nil, "Nightforge's or Steam's own doesn't")
        check(GameProcesses.question([window(7000, 380, 330, number: 90), window(7000, 500, 200, number: 91)], pids: game) == 90,
              "two: the frontmost")

        // macOS asks: Tomb Raider's access to its drive lay under the curtain (2.11.), drawn by
        // UserNotificationCenter, and the player saw only "Not starting?".
        let table = [
            GameProcesses.Entry(pid: 78961, parent: 1, command: "/System/Library/CoreServices/UserNotificationCenter.app/Contents/MacOS/UserNotificationCenter"),
            GameProcesses.Entry(pid: 59116, parent: 1, command: "/System/Library/CoreServices/CoreServicesUIAgent.app/Contents/MacOS/CoreServicesUIAgent"),
            GameProcesses.Entry(pid: 31541, parent: 1, command: "/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/"
                                + "universalAccessAuthWarn.app/Contents/MacOS/universalAccessAuthWarn launchd -s"),
            GameProcesses.Entry(pid: 812, parent: 1, command: "/System/Library/Frameworks/Security.framework/Versions/A/MachServices/"
                                + "SecurityAgent.bundle/Contents/MacOS/SecurityAgent"),
            GameProcesses.Entry(pid: 900, parent: 1, command: "/System/Library/CoreServices/AuthorizationPromptService.app/Contents/MacOS/AuthorizationPromptService"),
            GameProcesses.Entry(pid: 700, parent: 1, command: "/System/Library/CoreServices/NotificationCenter.app/Contents/MacOS/NotificationCenter"),
            GameProcesses.Entry(pid: 701, parent: 1, command: "/System/Library/CoreServices/GameOverlayUI.app/Contents/MacOS/GameOverlayUI"),
            GameProcesses.Entry(pid: 702, parent: 1, command: "/Users/x/Games/UserNotificationCenter.app/Contents/MacOS/UserNotificationCenter"),
            GameProcesses.Entry(pid: 7000, parent: 1, command: "/Volumes/Nightforge Games/steamapps/common/Tomb Raider/Tomb Raider.app/Contents/MacOS/TombRaider"),
        ]
        let askers = GameProcesses.macOSAskers(in: table)
        check(askers == [78961, 59116, 31541, 812, 900],
              "macOS's askers: TCC's (UserNotificationCenter, AuthorizationPromptService), Gatekeeper's, Accessibility's, the password's")
        check(!askers.contains(700), "the notifications' banners ask nothing")
        check(!askers.contains(701), "nor Apple's Game Overlay")
        check(!askers.contains(702), "nor a program named like one outside the system")
        check(!askers.contains(7000), "nor the game")
        check(GameProcesses.macOSQuestion([window(78961, 420, 190, layer: 8, number: 120)], askers: askers) == 120,
              "the drive's permission: its window")
        check(GameProcesses.macOSQuestion([window(812, 420, 260, layer: 1000, number: 121)], askers: askers) == 121,
              "a password's, however high it lies")
        check(GameProcesses.macOSQuestion([window(7000, 420, 190, number: 122)], askers: askers) == nil, "the game's own isn't macOS's")
        check(GameProcesses.macOSQuestion([window(78961, 420, 190, alpha: 0)], askers: askers) == nil, "an invisible one doesn't")
        check(GameProcesses.macOSQuestion([window(78961, 40, 20)], askers: askers) == nil, "nor a sliver")
        check(GameProcesses.macOSQuestion([window(78961, 420, 190, layer: -20)], askers: askers) == nil, "nor one below the windows")
        check(GameProcesses.macOSQuestion([], askers: askers) == nil, "nothing asks: none")
        check(GameProcesses.macOSQuestion([window(78961, 420, 190, number: 123), window(59116, 500, 300, number: 124)], askers: askers) == 123,
              "two: the frontmost")
        check(GameProcesses.macOSQuestions([window(78961, 420, 190, number: 123), window(7000, 420, 190, number: 125),
                                            window(59116, 500, 300, number: 124)], askers: askers) == [123, 124],
              "all of them, the frontmost first: the curtain goes under the backmost")

        // The game test samples the game's own program, not a launcher waiting for it.
        check(GameProcesses.biggest([]) == nil, "no processes, nothing to sample")
        check(GameProcesses.biggest([999_999, getpid()]) == getpid(), "the one with memory, not one that's gone")
    }

    /// The curtain at each look: down only once the game itself is in front, and up again when
    /// another app takes the front from it (the TV test on 1.11.: the Claude app came up instead).
    /// The rest of the picture before the curtain sinks (the user's decision of 23.11.2026): 1 s for a game proven on this
    /// Mac whose first picture fills the screen, 2 s for every other – and always for Overwatch and anti-cheat games.
    static func curtainRest() {
        let screen = CGSize(width: 1512, height: 982)
        let wukong = GameID.steam(2_358_720).key
        func rest(_ game: String = wukong, proven: Bool = true, antiCheat: Bool = false, first: String? = "1512×982",
                  now: String? = "1512×982", on: CGSize? = screen) -> TimeInterval {
            LibraryModel.pictureSteadyNeeded(game: game, proven: proven, antiCheat: antiCheat, firstPicture: first, picture: now, screen: on)
        }
        let short = LibraryModel.pictureSteadyProven, full = LibraryModel.pictureSteady
        check(short == 1 && full == 2, "1 s against 2 s")
        // The four cases: proven or not, the first picture the screen's size or not.
        check(rest() == short, "proven here, first picture full screen: 1 s")
        check(rest(first: "668×434", now: "668×434") == full, "proven here, a smaller first picture (Wukong's benchmark, 22.11.): 2 s")
        check(rest(proven: false) == full, "no proof on this Mac, full screen: 2 s")
        check(rest(proven: false, first: "1512×949", now: "1512×949") == full, "no proof, a window under the menu bar (Valheim): 2 s")
        // Overwatch and anti-cheat games keep the full rest, whatever they proved.
        check(rest(GameID.steam(2_357_570).key) == full, "Overwatch on Steam: 2 s, proven and full screen as it may be")
        check(rest(GameID.battlenet("pro").key) == full, "Overwatch as Battle.net's title: 2 s")
        check(rest(antiCheat: true) == full, "an anti-cheat game: 2 s")
        // Without evidence it stays long: a start that hasn't said yet what it proved counts as an anti-cheat game unproven.
        check(rest(proven: false, antiCheat: true) == full, "nothing known of the start: 2 s")
        // Only the first picture counts, and only while it keeps its size.
        check(rest(first: "1392×742", now: "1512×982") == full, "the screen's size only after another one first (Overwatch, 8.11.): 2 s")
        check(rest(first: nil, now: "1512×982") == full && rest(first: "1512×982", now: nil) == full, "no picture known: 2 s")
        check(rest(on: nil) == full, "no screen known: 2 s")
        check(rest(first: "1513×981", now: "1513×981") == short, "a point either way is still the screen's size")
        check(rest(first: "1512×980", now: "1512×980") == full, "two points short is a window, not the screen")
        check(!LibraryModel.fillsScreen("1512x982", screen: screen) && !LibraryModel.fillsScreen("", screen: screen),
              "a size that isn't one: not the screen")
        // The start hands the watch what it knows, fresh at each Play.
        let model = (try? String(contentsOfFile: "Sources/Nightforge/LibraryModel.swift", encoding: .utf8)) ?? ""
        check(model.contains("curtainProof = (game.gameID.key, wayConfirmed, handsOff)"), "the proof: the start's own way confirmed, its anti-cheat")
        check(model.contains("curtainProof = nil\n        notePhase(game, \"Play\")"), "nothing left over from the start before")
        check(model.contains("antiCheat: proof?.antiCheat ?? true"), "without the start's word, as an anti-cheat game")
        check(model.contains("else if size != firstPicture { firstSizeKept = false }")
              && model.contains("picture: firstSizeKept ? pictureSize?.size : nil"),
              "a picture that changed its size once never gets the short rest, back at its first size or not")
    }

    static func curtain() {
        func step(lowered: Bool = false, gameFront: Bool = false, nightforgeFront: Bool = false, macOS: Bool = false,
                  here: Bool = false, anywhere: Bool = false, asks: Bool = false, frontFor: TimeInterval = 0,
                  settle: TimeInterval = 1, guardOver: Bool = false, pictureFor: TimeInterval = 0, broughtBack: Int = 0,
                  playerActed: Bool = false, shieldOnly: Bool = false, steadyFor: TimeInterval = .infinity,
                  steadyNeeded: TimeInterval = LibraryModel.pictureSteady) -> LibraryModel.CurtainStep {
            LibraryModel.curtainStep(lowered: lowered, gameFront: gameFront, nightforgeFront: nightforgeFront, macOSAsks: macOS,
                                     windowHere: here, windowAnywhere: anywhere || here, asks: asks, frontFor: frontFor,
                                     settle: settle, guardOver: guardOver, pictureFor: pictureFor, broughtBack: broughtBack,
                                     playerActed: playerActed, shieldOnly: shieldOnly, steadyFor: steadyFor, steadyNeeded: steadyNeeded)
        }
        // Overwatch, 8.11. 14:53: its window went 1392×742, 1342×710, and only then the display mode.
        check(step(gameFront: true, here: true, frontFor: 1, steadyFor: 0.5) == .wait, "the picture's size still changing: the curtain stays")
        check(step(gameFront: true, here: true, frontFor: 1, steadyFor: 2) == .lower, "steady for 2 s: the curtain sinks")
        check(step(gameFront: true, here: true, frontFor: 1, pictureFor: 15, steadyFor: 0) == .lower, "the ceiling holds whatever the size does")
        check(step(gameFront: true, here: true, frontFor: 1, steadyFor: 1) == .wait, "1 s is too short for the full rest")
        check(step(gameFront: true, here: true, frontFor: 1, steadyFor: 1, steadyNeeded: 1) == .lower, "the short rest: the curtain sinks after 1 s")
        check(step(gameFront: true, here: true, frontFor: 0.5, steadyFor: 1, steadyNeeded: 1) == .wait, "the short rest still waits for the game's second in front")
        check(step(gameFront: true, here: true, frontFor: 1, steadyFor: 0.5, steadyNeeded: 1) == .wait, "and for its size to stay that second")
        curtainRest()
        check(!LibraryModel.fetchesFrontItself(again: false, active: false), "a plain handover doesn't go through Launch Services")
        check(!LibraryModel.fetchesFrontItself(again: true, active: true), "Nightforge in front already: it hands over as ever")
        check(LibraryModel.fetchesFrontItself(again: true, active: false), "fetching a game back from behind needs a real round through the front")
        check(GameBackdrop.curtainLevel(overShield: false) < Int(CGShieldingWindowLevel()), "no capture: under ⌘-Tab and macOS's alerts")
        check(GameBackdrop.curtainLevel(overShield: true) > Int(CGShieldingWindowLevel()) + 2, "over the shield and the game above it (L…630)")
        check(GameBackdrop.curtainLevel(overShield: true) <= GameOverlay.highestLevel, "no level above the highest there is")
        check(GameOverlay.panelLevel(coverLevel: GameBackdrop.curtainLevel(overShield: true)) == GameOverlay.highestLevel,
              "the overlay over a curtain at the top: at the top too, ordered in front")
        func captureWindow(_ pid: Int32, _ layer: Int) -> [String: Any] {
            [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: layer)]
        }
        let shieldLevel = Int(CGShieldingWindowLevel())
        check(GameProcesses.screenCaptured([captureWindow(7000, shieldLevel)], me: 401), "a game's shield: captured")
        check(!GameProcesses.screenCaptured([captureWindow(401, shieldLevel + 3)], me: 401), "Nightforge's own curtain over a shield is no capture")
        check(!GameProcesses.screenCaptured([captureWindow(7000, 0)], me: 401), "a normal window: no capture")
        // Whose shield stands (15.11.2026): each owner once, by number and name, Nightforge's own windows left out.
        func named(_ pid: Int32, _ layer: Int, _ name: String?) -> [String: Any] {
            var window = captureWindow(pid, layer)
            if let name { window[kCGWindowOwnerName as String] = name }
            return window
        }
        let owners = GameProcesses.shieldOwners([named(7000, shieldLevel, "wine64-preloader"), named(7000, shieldLevel + 2, "wine64-preloader"),
                                                 named(401, shieldLevel + 3, "Nightforge"), named(7100, 0, "Steam"), named(7200, shieldLevel, nil)], me: 401)
        check(owners.map(\.pid) == [7000, 7200] && owners.map(\.name) == ["wine64-preloader", "?"],
              "the shield's owners, once each, not Nightforge's curtain, not a normal window (\(owners))")
        check(GameProcesses.captureNote(owners: [], modes: [(1, "1512×982", 120)]) == "no shield, display 1 1512×982 at 120 Hz", "nothing taken")
        check(GameProcesses.captureNote(owners: [(7000, "Nightforge Game")], modes: [(1, "1512×982", 60), (2, "1920×1080", 0)])
              == "shield of Nightforge Game (7000), display 1 1512×982 at 60 Hz, display 2 1920×1080",
              "whose shield stands, each display's mode, no rate where macOS gives none")
        check(GameProcesses.captureNote(owners: [(7000, "wine64-preloader"), (7200, "?")], modes: []) == "shield of wine64-preloader (7000), ? (7200)",
              "two owners")
        check(GameProcesses.captureNote().hasPrefix("no shield") || GameProcesses.captureNote().hasPrefix("shield of"), "as it stands now, on this Mac")
        // Its own full screen hides its picture (Overwatch, 15.11.2026, overwatch-2 run 2): the list of all windows.
        func listed(_ pid: Int32, _ layer: Int, _ width: Int, _ height: Int, on: Bool) -> [String: Any] {
            var window = captureWindow(pid, layer)
            window[kCGWindowBounds as String] = ["X": 0, "Y": 0, "Width": width, "Height": height]
            window[kCGWindowIsOnscreen as String] = NSNumber(value: on)
            return window
        }
        let helpers = (0..<3).map { _ in listed(7000, 0, 500, 500, on: false) }  // Wine's hidden 500×500 ones
        let curtain = listed(401, shieldLevel + 3, 1512, 982, on: true)
        let hidden = helpers + [listed(7000, shieldLevel + 2, 1512, 982, on: false), listed(7000, shieldLevel, 1512, 982, on: true),
                                listed(7000, shieldLevel + 1, 1512, 982, on: false), curtain]
        check(GameProcesses.ownCaptureHides(hidden, pids: [7000]), "its shield on the screen, its big window off: hidden by its own full screen")
        let shown = helpers + [listed(7000, shieldLevel + 2, 1512, 982, on: true), listed(7000, shieldLevel, 1512, 982, on: true), curtain]
        check(!GameProcesses.ownCaptureHides(shown, pids: [7000]), "its window over its shield: the picture shows (the good runs)")
        let borderless = helpers + [listed(7000, 0, 1512, 982, on: false), curtain]
        check(!GameProcesses.ownCaptureHides(borderless, pids: [7000]), "no shield of its own (borderless window): not this case")
        let anothers = helpers + [listed(7000, 0, 1512, 982, on: false), listed(7300, shieldLevel, 1512, 982, on: true), curtain]
        check(!GameProcesses.ownCaptureHides(anothers, pids: [7000]), "another game's shield: not its own full screen")
        let helpersOnly = helpers + [listed(7000, shieldLevel, 1512, 982, on: true), curtain]
        check(!GameProcesses.ownCaptureHides(helpersOnly, pids: [7000]), "only Wine's small hidden windows: no picture that is hidden")
        check(!GameProcesses.ownCaptureHides(hidden, pids: []), "no game processes: nothing")
        func hides(_ hides: Bool = true, front: Bool = true, back: Int = 2, for seconds: TimeInterval = 10) -> Bool {
            LibraryModel.fullScreenHidesPicture(hides: hides, gameFront: front, broughtBack: back, hiddenFor: seconds)
        }
        check(hides(), "hidden 10 s with the game in front, after two fetches: said")
        check(!hides(for: 3), "off for a moment, as in the runs with a picture: not yet")
        check(!hides(back: 1, for: 30), "not fetched back twice yet: Nightforge tries first")
        check(!hides(front: false), "the game not in front: not this case")
        check(!hides(false, for: 60), "not hidden: never")
        // What the curtain says then (board "Vorhang nach der Regel", the player's pick of 15.11.2026): a line, a sentence.
        let known = LibraryModel.fullScreenWords(setting: "Options › Video › Borderless Windowed")
        let general = LibraryModel.fullScreenWords(setting: nil)
        check(known.line == general.line && known.sentence.contains("Options › Video › Borderless Windowed") && known.sentence.contains("⌘⇥")
              && general.sentence.contains("⌘⇥") && general.sentence != known.sentence, "where its profile knows the place, it's said; else in general")
        check(step(gameFront: true, anywhere: true, frontFor: 5, broughtBack: 0, shieldOnly: true) == .bringBack,
              "only the black shield on screen: its real window is fetched")
        check(step(gameFront: true, anywhere: true, frontFor: 5, broughtBack: 2, shieldOnly: true) == .wait,
              "still only the shield after two tries: no curtain down for a black screen, \"Not starting?\" comes in its time")
        check(step(gameFront: true, anywhere: true, frontFor: 5, broughtBack: 2) == .lower,
              "a window off the screen without a shield sinks the curtain as before")

        // The pointer under the curtain: the panel only over the game itself.
        func pointer(gameFront: Bool = false, picture: Bool = false, second: Bool = false, newFront: Bool = false,
                     nightforge: Bool = false) -> LibraryModel.PointerStep {
            LibraryModel.pointerUnderCurtain(gameFront: gameFront, picture: picture, frontForSecond: second, newFront: newFront,
                                             nightforgeFront: nightforge)
        }
        check(pointer(gameFront: true, second: true) == .overGame, "the game a second in front without a picture: hidden over it")
        check(pointer(gameFront: true, picture: true, second: true) == .park, "with a picture: never its keys, only moved out of it")
        check(pointer(gameFront: true, picture: true) == .park, "the picture there, in front only just: moved at once, no panel")
        check(pointer(gameFront: true) == .leave, "only just in front: not yet")
        check(pointer(newFront: true, nightforge: true) == .fromNightforge, "Nightforge in front: no panel needed")
        check(pointer(newFront: true) == .leave, "Steam Helper, Claude or Finder in front: its keys stay its own (8.11.)")
        check(pointer() == .leave, "nothing changed: nothing to do")
        check(step() == .wait, "no window yet: the curtain waits")
        check(step(here: true) == .handOver, "its window is there, another app in front: the game gets the front")
        check(step(anywhere: true) == .handOver, "Mafia II's first start: its window in another Space, behind – handed over too")
        check(step(nightforgeFront: true, here: true) == .handOver, "Nightforge still in front: handed over too")
        check(step(gameFront: true, here: true, frontFor: 0.5) == .wait, "the game in front only just: a moment more")
        check(step(gameFront: true, here: true, frontFor: 1) == .lower, "the game in front for a second: the curtain sinks")
        check(step(gameFront: true, anywhere: true, frontFor: 3) == .wait, "in front, its window not on the Space shown yet: waits a moment")
        check(step(gameFront: true, frontFor: 3) == .wait, "in front without a window of a game's size: waits")
        check(step(lowered: true, gameFront: true) == .wait, "down and the game in front: all well")
        check(step(lowered: true) == .raiseAgain, "down and another app took the front: up again, back to the game")
        check(step(lowered: true, nightforgeFront: true, playerActed: true) == .done, "⌘-Tab or a click to Nightforge: the player's choice, the watch ends")
        // Valheim on 7.11.: macOS handed Nightforge the front, the watch took it for the player and ended.
        check(step(lowered: true, nightforgeFront: true) == .raiseAgain, "Nightforge in front by itself: the game gets the front back")
        check(step(lowered: true, guardOver: true) == .done, "after the guard time the front is the player's")
        // Up again once already (Sonic Mania on 1.11. built its window anew and the curtain came and went).
        let again = LibraryModel.settleAgain
        check(step(gameFront: true, here: true, frontFor: 1.5, settle: again) == .wait, "up again: one second isn't enough")
        check(step(gameFront: true, here: true, frontFor: again, settle: again) == .lower, "the game kept the front a while: it sinks")
        // In front with its window off the screen: shrunk into the Dock, or in a Space not shown.
        let patience = LibraryModel.windowAwayPatience
        check(step(gameFront: true, anywhere: true, frontFor: patience) == .bringBack, "its window off the screen: fetched back, activating it does nothing")
        check(step(gameFront: true, anywhere: true, frontFor: patience, broughtBack: 1) == .bringBack, "once more")
        check(step(gameFront: true, anywhere: true, frontFor: patience, broughtBack: LibraryModel.maxBroughtBack) == .lower,
              "it won't come: the curtain goes all the same, a running game is never left under it")
        check(step(gameFront: true, frontFor: 60) == .wait, "no window of a picture's size anywhere: nothing to fetch")
        check(step(gameFront: true, macOS: true, anywhere: true, frontFor: 30) == .wait, "macOS asks: its question keeps the front")
        // The ceiling: a picture under the curtain whoever has the front.
        let ceiling = LibraryModel.curtainCeiling
        check(step(here: true, pictureFor: ceiling - 1) == .handOver, "its picture for a while, another app in front: still handing over")
        check(step(here: true, pictureFor: ceiling) == .lower, "its picture for long enough: the curtain sinks, whoever has the front")
        check(step(nightforgeFront: true, here: true, pictureFor: ceiling) == .lower, "Nightforge in front too")
        check(step(macOS: true, here: true, pictureFor: ceiling) == .wait, "not while macOS's question holds the start")
        // A question of the game's before any picture: the game gets the front, its window goes over the curtain.
        check(step(asks: true) == .handOver, "a question, another app in front: the game gets the front")
        check(step(nightforgeFront: true, asks: true) == .handOver, "Nightforge in front: handed over too")
        check(step(gameFront: true, asks: true) == .makeWay, "the game in front with its question: over the curtain")
        check(step(gameFront: true, anywhere: true, asks: true) == .makeWay, "a picture elsewhere doesn't keep it under")
        check(step(gameFront: true, here: true, asks: true, frontFor: 1) == .lower, "the picture is there: the curtain sinks as ever")
        check(step(lowered: true, gameFront: true, asks: true) == .wait, "down already: nothing more")
        // macOS asks during the start: the watch looks for the game all the same (ABZU and The Forest
        // ran under Tomb Raider's question on 3.11. and counted as hanging without a picture).
        check(step(nightforgeFront: true, macOS: true, here: true) == .wait, "macOS asks, the game's window is there: not handed the front")
        check(step(macOS: true, asks: true) == .wait, "nor for a question of its own")
        check(step(gameFront: true, macOS: true, here: true, frontFor: 0.5) == .wait, "the game took the front: a moment more")
        check(step(gameFront: true, macOS: true, here: true, frontFor: 1) == .lower,
              "the game in front with its window: the curtain sinks, the question over it")
        check(step(gameFront: true, macOS: true, asks: true) == .makeWay, "the game's question in front: over the curtain too")
        check(step(lowered: true, macOS: true) == .wait, "down, macOS's question in front: the curtain stays down")
        check(step(lowered: true, nightforgeFront: true, macOS: true, playerActed: true) == .done, "the player went to Nightforge meanwhile: the watch ends")
        check(step(lowered: true, nightforgeFront: true, macOS: true) == .wait, "by itself, macOS's question open: the question keeps the front")
        check(step(lowered: true, macOS: true, guardOver: true) == .done, "after the guard time: the watch ends")

        // Steam's question before the start (ShowInterstitials, Black Myth: Wukong on 1.11.): the
        // curtain goes for it and comes back once it's answered, the watch goes on.
        func turn(asks: Bool = false, asked: Bool = false, goesOn: Bool = true, wrong: Bool = false) -> LibraryModel.SteamTurn {
            LibraryModel.steamTurn(asks: asks, asked: asked, startGoesOn: goesOn, wentWrong: wrong)
        }
        check(turn() == .none, "no question: the curtain watches as ever")
        check(turn(asks: true) == .away, "Steam asks: the curtain goes, Steam's window shows")
        check(turn(asks: true, asked: true) == .wait, "still asking: the watch waits")
        check(turn(asked: true) == .back, "answered, the start goes on: the curtain again, its watch with it")
        check(turn(asks: true, goesOn: false) == .over, "the start called off while Steam asks: the watch ends")
        check(turn(asked: true, goesOn: false) == .over, "answered with Cancel: no curtain again")
        check(turn(asked: true, wrong: true) == .over, "answered, then Steam couldn't start it: no curtain over the message")
        check(turn(asks: true, wrong: true) == .none, "a start gone wrong is the watch's own: curtain away, watch over")

        // Steam's question on the curtain (the board's variant C).
        check(LibraryModel.steamAsksOnCurtain(savesToChoose: false), "Steam's question or its sign-in: the curtain stays")
        check(!LibraryModel.steamAsksOnCurtain(savesToChoose: false, battleNet: true), "Battle.net's question isn't Steam's: its window comes, the curtain goes")
        check(!LibraryModel.steamAsksOnCurtain(savesToChoose: true), "the saves' sheet is in Nightforge's window, under the curtain: it goes")
        func onCurtain(_ lowest: Int? = nil, since: TimeInterval = 1, saves: Bool = false) -> LibraryModel.SteamOnCurtain {
            LibraryModel.steamOnCurtainStep(lowest: lowest, sinceSeen: since, savesToChoose: saves)
        }
        check(onCurtain(401) == .lieUnder(401), "its window is there: right under it")
        check(onCurtain() == .wait, "unhidden just now, it needs a moment")
        check(onCurtain(since: LibraryModel.steamWindowPatience) == .giveUp, "no window to be found: the curtain goes as it used to, nothing hangs on it")
        check(onCurtain(401, since: 100) == .lieUnder(401), "there after all: the time doesn't count")
        check(onCurtain(401, saves: true) == .giveUp, "the saves' sheet comes up as well: the page has to show")
        func steam(_ number: Int, owner: Int32 = 7, _ width: Int = 700, _ height: Int = 440, layer: Int = 0, alpha: Double = 1) -> [String: Any] {
            [kCGWindowNumber as String: number as NSNumber, kCGWindowOwnerPID as String: NSNumber(value: owner), kCGWindowLayer as String: layer as NSNumber,
             kCGWindowAlpha as String: alpha as NSNumber,
             kCGWindowBounds as String: ["X": 0 as NSNumber, "Y": 0 as NSNumber, "Width": width as NSNumber, "Height": height as NSNumber]]
        }
        check(GameProcesses.steamWindows([steam(1), steam(2, 380, 200), steam(3, owner: 9)], pids: [7]) == [1, 2], "Steam's windows, front to back, nobody else's")
        check(GameProcesses.steamWindows([steam(1, 40, 20), steam(2, 300, 60)], pids: [7]).isEmpty, "its tiny menu windows don't count")
        check(GameProcesses.steamWindows([steam(1, alpha: 0)], pids: [7]).isEmpty, "an invisible one neither")
        check(GameProcesses.steamWindows([steam(1, layer: 1000)], pids: [7]).isEmpty, "nothing at a level the curtain can't lie under")
        var bar = PadSymbols()
        bar.back = "b.circle.fill"
        check(CurtainEscape.Reason.steamAsks.atOnce, "B goes back at once from Steam's question")
        check(CurtainEscape.tip(.steamAsks, pad: bar).symbols == ["b.circle.fill"] && CurtainEscape.tip(.steamAsks, pad: bar).text == L10n.t("Back to Nightforge"), "the bar names B")
        check(CurtainEscape.tip(.steamAsks, pad: nil).symbols.isEmpty, "no controller: the bar leaves B out")

        // The thin bar and the line under it.
        check(LibraryModel.curtainProgress(phase: .updating(0.42)) == 0.42, "how far the update is")
        check(LibraryModel.curtainProgress(phase: .updating(nil)) == nil, "no figure, no bar")
        check(LibraryModel.curtainProgress(phase: .startingSteam) == nil, "no update, no bar")
        check(LibraryModel.curtainProgress(phase: nil) == nil, "no phase, no bar")
        check(LibraryModel.curtainProgress(phase: .updating(1.2)) == 1 && LibraryModel.curtainProgress(phase: .updating(-1)) == 0, "never past its ends")
        check(LibraryModel.curtainHint(progress: 0.4, speed: "18 MB/s", launchHint: "hint") == "18 MB/s", "with the bar: the speed under it")
        check(LibraryModel.curtainHint(progress: 0.4, speed: nil, launchHint: "hint") == "hint", "no speed yet: what's going on")
        check(LibraryModel.curtainHint(progress: nil, speed: "18 MB/s", launchHint: "hint") == "hint", "no bar: the hint as before")

        // What takes the curtain away now that it's up from Play on (`launchMac`, `launch`).
        func asks(confirm: Bool = false, phase: LaunchPhase? = nil, saves: Bool = false) -> Bool {
            LibraryModel.startAsksPlayer(needsConfirmation: confirm, phase: phase, savesToChoose: saves)
        }
        check(!asks(), "nothing to answer")
        check(asks(confirm: true), "Steam's question")
        check(asks(phase: .signInAgain), "Steam asks to sign in again")
        check(asks(phase: .signInInSteamWindow), "Steam for Mac's sign-in, under the curtain now")
        check(asks(saves: true), "the choice of saves is a sheet in Nightforge's window")
        check(!asks(phase: .signingIn), "signing in by itself needs nobody")
        check(!asks(phase: .startingSteamForMac), "the Steams changing over stay under the curtain")
        check(!asks(phase: .savingToCloud), "… so does the save going up")

        // Steam's dialogs of their own against its routine steps (console_log of both Steams, 8.11.).
        func dialog(_ what: String) -> Bool {
            MacSteam.waitsInDialog("[2026-11-08 13:30:55] GameAction [AppID 442070, ActionID 7] : LaunchApp waiting for user response to \(what)"[...])
        }
        check(dialog("ShowLaunchOption \"\""), "the pick among launch options has its own window")
        check(dialog("ShowEula \"\""), "a licence too")
        check(dialog("SynchronizingCloud \"syncfailed\""), "a cloud sync that failed too")
        check(dialog("SynchronizingCloud \"cloudconflict\""), "a cloud conflict too")
        check(dialog("KickingOtherSession \"OxyRail\""), "another session to kick too")
        check(!dialog("ShowInterstitials \"\""), "ShowInterstitials needs the main window shown")
        check(!dialog("CreatingProcess \"\""), "CreatingProcess goes on by itself")
        check(!MacSteam.waitsInDialog("GameAction [AppID 442070] : LaunchApp continues with user response \"\""[...]), "no question, no dialog")
        macOSWait()
        ownQuestion()

        // Steam's question itself: its hidden window first, the player only if it still waits
        // (Left 4 Dead 2 on 2.11.: ShowInterstitials went on 1 s after the window, 5 s in).
        var sent = 0
        check(!LibraryModel.asksAgain(cancelled: true) { sent += 1 } && sent == 0, "the player left the start: Steam isn't asked again behind their back")
        check(LibraryModel.asksAgain(cancelled: false) { sent += 1 } && sent == 1, "the start goes on: Steam is asked again")
        func question(_ waited: Int, shownFor: Int? = nil) -> LibraryModel.SteamQuestionStep {
            LibraryModel.steamQuestionStep(waited: waited, shownFor: shownFor)
        }
        check(question(2) == .wait, "a routine step Steam answers within seconds: nothing")
        check(question(3) == .showWindow, "3 s: Steam's window, which some steps need before they go on")
        check(question(4, shownFor: 1) == .wait, "the window shown: the curtain stays while Steam may go on by itself")
        check(question(7, shownFor: 4) == .wait, "still within its grace")
        check(question(8, shownFor: LibraryModel.steamAnswerGrace) == .askPlayer, "still waiting 5 s after the window: the player is asked")

        // The time a question stands is the player's, not the start's.
        func follows(quiet: Int = 0, _ seconds: Int, onPlayer: Int = 0) -> Bool {
            LibraryModel.followsSteam(quietSeconds: quiet, seconds: seconds, onPlayerSeconds: onPlayer)
        }
        check(follows(899), "no question: within the 15 minutes the start goes on")
        check(!follows(900), "no question: 15 minutes are the end of it")
        check(!follows(quiet: 120, 130), "two minutes without a word: over, as before")
        check(follows(5_000, onPlayer: 4_900), "a licence open for over an hour: the start still waits")
        check(follows(5_001, onPlayer: 4_900), "a yes after it: the rest of the start has its time")
        check(!follows(5_800, onPlayer: 4_900), "and the 15 minutes count again for what isn't the player's")
        check(!follows(quiet: 120, 5_000, onPlayer: 4_900), "silence after the question ends it too")

        // A start judged by its first seconds that ends early (Control on 2.11., every way): the start
        // tells what's next under the same curtain – not when it's an end like any other.
        check(LibraryModel.startJudgesEnd(quitByPlayer: false, showedPicture: false), "gone without a picture: the start decides, the curtain stays")
        check(!LibraryModel.startJudgesEnd(quitByPlayer: true, showedPicture: false), "Quit Game: back to Nightforge at once")
        check(!LibraryModel.startJudgesEnd(quitByPlayer: false, showedPicture: true), "it showed a picture: an end like any other")
    }

    /// The game's own question, answered by the player – Unity's configuration window, Quit: The Forest
    /// ended without a picture on 3.11., and the start went on to its next way. And a splash isn't a
    /// question (ABZU's Unreal splash, 601×201, showed "asking" for a moment).
    static func ownQuestion() {
        // The order: its question seen (the curtain made way), the player clicks Quit, the window goes,
        // and Wine ends its processes some seconds later (more than the 3 s first allowed, 4.11.).
        check(LibraryModel.answered(inputBefore: 0.6, shownFor: 8, inFront: true), "the window went 0.6 s after a click on it: answered")
        check(LibraryModel.endedAtOwnQuestion(answeredAgo: 9), "its processes gone 9 s after: the player's")
        check(LibraryModel.endedAtOwnQuestion(answeredAgo: LibraryModel.ownQuestionGrace), "within \(Int(LibraryModel.ownQuestionGrace)) s")
        let start = Date(timeIntervalSince1970: 1_793_800_000), end = start.addingTimeInterval(20)
        check(LibraryModel.ownQuestionEndStands(end: end, startedAt: start, lastRunning: end.addingTimeInterval(-1), graphicsFailed: false, crashed: false),
              "so the start tries no other way")
        // Not the player's: a splash gone by itself, a click elsewhere or from before, an end long after answering.
        check(!LibraryModel.answered(inputBefore: 30, shownFor: 8, inFront: true), "no click or key before it went: no one answered it")
        check(!LibraryModel.answered(inputBefore: 2, shownFor: 1, inFront: true), "a click from before the window came: not its answer")
        check(!LibraryModel.answered(inputBefore: 0.5, shownFor: 8, inFront: false), "another app in front: a click there, not on it")
        check(!LibraryModel.endedAtOwnQuestion(answeredAgo: 40), "Wukong's warning answered long before the end: the way's")
        check(!LibraryModel.endedAtOwnQuestion(answeredAgo: nil), "no answered question: the way's")
        // A launcher's window taken as a question, the launcher gone, the game itself started and crashed (Control).
        check(!LibraryModel.ownQuestionEndStands(end: end, startedAt: start, lastRunning: end.addingTimeInterval(6), graphicsFailed: false, crashed: false),
              "a process of the game's ran after that end: a handover, the way's")
        check(!LibraryModel.ownQuestionEndStands(end: start.addingTimeInterval(-5), startedAt: start, lastRunning: nil, graphicsFailed: false, crashed: false),
              "an end from a start before: as ever")
        // Play in Unity's window, then the graphics fail at once or it crashes (an Unreal crash report too): the way's after all.
        check(!LibraryModel.ownQuestionEndStands(end: end, startedAt: start, lastRunning: nil, graphicsFailed: true, crashed: false), "the graphics failed: the next way")
        check(!LibraryModel.ownQuestionEndStands(end: end, startedAt: start, lastRunning: nil, graphicsFailed: false, crashed: true), "a crash: the next way")
        check(!LibraryModel.ownQuestionEndStands(end: nil, startedAt: start, lastRunning: nil, graphicsFailed: false, crashed: false), "not at its question: as ever")

        // A thin window takes a while to count as a question; a dialog counts at once.
        check(!LibraryModel.takenAsQuestion(CGSize(width: 601, height: 201), standing: 1), "ABZU's splash, a second in: not asking")
        check(LibraryModel.takenAsQuestion(CGSize(width: 601, height: 201), standing: LibraryModel.thinPatience),
              "standing \(Int(LibraryModel.thinPatience)) s: a question after all (a wide error box)")
        check(LibraryModel.takenAsQuestion(CGSize(width: 464, height: 438), standing: 0), "Unity's configuration window: at once")
        check(LibraryModel.takenAsQuestion(CGSize(width: 286, height: 251), standing: 0), "Wukong's driver warning: at once")
        check(LibraryModel.takenAsQuestion(CGSize(width: 800, height: 330), standing: 0), "a wide launcher question under 2.5 : 1: at once")
        // Unity's window while the helper is to press Play! in it: under the curtain, unless it stands too long.
        check(!LibraryModel.takenAsQuestion(CGSize(width: 464, height: 438), standing: 1, helperPresses: true),
              "the helper about to press Play!: the curtain stays over it")
        check(LibraryModel.takenAsQuestion(CGSize(width: 464, height: 438), standing: LibraryModel.helperPatience, helperPresses: true),
              "still there after \(Int(LibraryModel.helperPatience)) s: the player's to answer")
    }

    /// A question of macOS's: the curtain under it, for three minutes at most – one that hangs or lies
    /// under another window held the start forever (review M8, 3.11.).
    static func macOSWait() {
        let start = Date(timeIntervalSince1970: 1_793_700_000)
        func turn(asking: Bool, since: Date? = nil, gaveUp: Bool = false, after seconds: TimeInterval = 0) -> LibraryModel.MacOSTurn {
            LibraryModel.macOSTurn(asking: asking, since: since, gaveUp: gaveUp, now: start.addingTimeInterval(seconds))
        }
        check(turn(asking: false) == .none, "nothing asks: the curtain as ever")
        check(turn(asking: true) == .makeWay, "macOS asks: the curtain under its window")
        check(turn(asking: true, since: start, after: 179) == .makeWay, "still asking within three minutes: still under it")
        check(turn(asking: true, since: start, after: LibraryModel.macOSPatience) == .giveUp,
              "three minutes: the curtain stops waiting, the start goes on")
        check(turn(asking: true, since: start, gaveUp: true, after: 600) == .none,
              "stopped waiting, the window still there: as without one, \"Not starting?\" may come")
        check(turn(asking: false, since: start, after: 30) == .answered, "answered: over everything again")
        check(turn(asking: false, since: start, gaveUp: true, after: 300) == .none, "gone after giving up: nothing more to do")
        check(LibraryModel.macOSPatience == 180, "three minutes")

        // A question from before the start (Tomb Raider's, unanswered on 3.11.) holds none: only one
        // that came up during it does.
        check(!LibraryModel.macOSAsksNow([297], before: [297]), "there at the first look: the start doesn't wait for it")
        check(turn(asking: LibraryModel.macOSAsksNow([297], before: [297])) == .none, "no wait, no \"answered\" later")
        check(LibraryModel.macOSAsksNow([301], before: []), "came up during the start: it waits")
        check(LibraryModel.macOSAsksNow([297, 301], before: [297]), "a new one beside the old one: it waits for that")
        check(!LibraryModel.macOSAsksNow([], before: [297]), "the old one answered meanwhile: nothing")
    }

    /// The way out of a curtain with no game under it: a Steam that hangs, an update without a limit.
    static func wayOut() {
        typealias L = CurtainEscape.Look
        func look(runs: Bool = false, goesOn: Bool = true, question: Bool = false, waited: TimeInterval = 40, updating: Bool = false,
                  still: TimeInterval? = nil, asked: TimeInterval? = nil) -> L {
            L(gameRuns: runs, startGoesOn: goesOn, questionUp: question, waited: waited, updating: updating, updateStillFor: still, askedAgo: asked)
        }
        check(CurtainEscape.reason(look(waited: 29)) == nil, "a cold Steam's first half minute: no way out offered yet")
        check(CurtainEscape.reason(look()) == .storeQuiet, "half a minute with no process: B works")
        check(CurtainEscape.reason(look(runs: true)) == nil, "the game runs or its curtain is down: B stays out")
        check(CurtainEscape.reason(look(goesOn: false)) == nil, "a start that's over has nothing to leave")
        check(CurtainEscape.reason(look(question: true)) == nil, "macOS asks: that comes first")
        check(CurtainEscape.reason(look(updating: true, still: 10)) == .updating, "an update that moves")
        check(CurtainEscape.reason(look(updating: true)) == .updating, "an update without figures counts as moving")
        check(CurtainEscape.reason(look(updating: true, still: CurtainEscape.updateStuckAfter)) == .updateStuck, "an update that stopped moving")

        check(!CurtainEscape.asks(look(waited: CurtainEscape.askAfter - 1)), "silent, not long enough to ask")
        check(CurtainEscape.asks(look(waited: CurtainEscape.askAfter)), "silent for a minute and a half: the question comes by itself")
        check(!CurtainEscape.asks(look(waited: 600, asked: CurtainEscape.askAgainAfter - 1)), "just answered: it doesn't come back at once")
        check(CurtainEscape.asks(look(waited: 600, asked: CurtainEscape.askAgainAfter)), "still nothing: asked again")
        check(!CurtainEscape.asks(look(waited: 3600, updating: true, still: 5)), "a long update that moves never interrupts by itself")
        check(!CurtainEscape.asks(look(waited: 3600, updating: true)), "nor one without figures, there's nothing to say it hangs")
        check(CurtainEscape.asks(look(waited: 600, updating: true, still: CurtainEscape.updateStuckAfter)), "a stuck update asks")
        check(CurtainEscape.askAfter < 120, "before Nightforge's own limit gives up on Steam")
        // Steam's update or setup over, the game not there yet: Steam goes on to it within seconds. REANIMAL, 21.12.2026: the
        // curtain had stood 5 min through the update, "Steam isn't answering" came by itself the second it ended, the player went
        // back – and Steam started the game 31 s later with nobody watching. The question counts from the end of Steam's work.
        func prepared(_ ago: TimeInterval?, waited: TimeInterval = 300, asked: TimeInterval? = nil) -> L {
            L(gameRuns: false, startGoesOn: true, waited: waited, askedAgo: asked, preparedAgo: ago)
        }
        check(CurtainEscape.reason(prepared(1)) == .storeQuiet, "right after the update B still leads out: the player's choice")
        check(!CurtainEscape.asks(prepared(1)), "but the question doesn't come by itself the moment the update ends")
        check(!CurtainEscape.asks(prepared(29)), "nor while Steam's install script after it ran half a minute")
        check(!CurtainEscape.asks(prepared(CurtainEscape.askAfter - 1)), "a minute and a half after it: not yet")
        check(CurtainEscape.asks(prepared(CurtainEscape.askAfter)), "silent that long after Steam's own work: it comes")
        check(CurtainEscape.asks(prepared(nil)), "no update or setup in this start: as before")
        check(!CurtainEscape.asks(prepared(600, waited: CurtainEscape.askAfter - 1)), "the curtain's own wait still counts")
        check(!CurtainEscape.asks(prepared(600, asked: CurtainEscape.askAgainAfter - 1)), "just answered: not again at once")
        check(CurtainEscape.asks(L(gameRuns: false, startGoesOn: true, waited: 600, updating: true, updateStillFor: CurtainEscape.updateStuckAfter,
                                   preparedAgo: 0)), "an update that stopped moving still asks, though it's seen at every look")

        var pad = PadSymbols()
        pad.back = "b.circle.fill"
        check(CurtainEscape.tip(.storeQuiet, pad: pad).symbols == ["b.circle.fill"], "with a controller: its B drawn")
        check(CurtainEscape.tip(.storeQuiet, pad: nil).symbols.isEmpty, "without one: Esc in words")
        // B works from half a minute on, the curtain names it only after a minute and a half (the user, 22.11.2026).
        check(CurtainEscape.openAfter == 30 && CurtainEscape.tipAfter == 90, "30 s and 90 s")
        for reason in [CurtainEscape.Reason.storeQuiet, .updating, .updateStuck] {
            check(!CurtainEscape.tipShows(reason, waited: CurtainEscape.openAfter) && !CurtainEscape.tipShows(reason, waited: CurtainEscape.tipAfter - 1)
                  && CurtainEscape.tipShows(reason, waited: CurtainEscape.tipAfter), "\(reason): B quietly from 30 s, named from 90 s")
        }
        for reason in [CurtainEscape.Reason.ownUpdate, .ownSaves, .steamAsks] {
            check(CurtainEscape.tipShows(reason, waited: 0), "\(reason): named at once, the player has something to do there")
        }
        check(CurtainEscape.tip(.storeQuiet, pad: pad).text == L10n.t("Back to Nightforge")
              && CurtainEscape.tip(.updating, pad: nil).text == L10n.t("Esc takes you back to Nightforge"), "no “Stuck?” in front of it")
        check(CurtainEscape.title(.updating, game: "Valheim", store: "Steam").contains("Valheim"), "the update's title names the game")
        check(CurtainEscape.title(.storeQuiet, game: "Control", store: "Epic Games").contains("Epic Games"), "whose start it is, not always Steam")

        // Epic's and GOG's update and save, which Nightforge runs itself.
        func own(update: Bool = false, saves: Bool = false, runs: Bool = false, goesOn: Bool = true, question: Bool = false, waited: TimeInterval = 0) -> L {
            L(gameRuns: runs, startGoesOn: goesOn, questionUp: question, waited: waited, ownUpdate: update, ownSaves: saves)
        }
        check(CurtainEscape.reason(own(update: true)) == .ownUpdate, "their update: B works from the first moment")
        check(CurtainEscape.reason(own(saves: true)) == .ownSaves, "their save: B works from the first moment")
        check(CurtainEscape.Reason.ownUpdate.atOnce && CurtainEscape.Reason.ownSaves.atOnce, "both end at once, as from the Play button")
        check(!CurtainEscape.Reason.storeQuiet.atOnce && !CurtainEscape.Reason.updating.atOnce, "what a store has already gets the question first")
        check(CurtainEscape.reason(own(update: true, runs: true)) == nil, "the game runs: B is the game's")
        check(CurtainEscape.reason(own(update: true, goesOn: false)) == nil, "a start that's over")
        check(CurtainEscape.reason(own(saves: true, question: true)) == nil, "macOS asks: that comes first")
        check(!CurtainEscape.asks(own(update: true, waited: 3600)), "a long Epic update never interrupts by itself")
        check(!CurtainEscape.asks(own(saves: true, waited: 3600)), "nor a save")

        // The progress on the curtain's line.
        check(LibraryModel.curtainStatus(phase: LaunchPhase.updating(0.42).title, shaders: false, gameRuns: false) == L10n.t("Updating … %ld%%", 42),
              "how far it is, on the curtain's line")
        check(LibraryModel.curtainStatus(phase: LaunchPhase.updating(nil).title, shaders: false, gameRuns: false) == L10n.t("Updating …"), "no figure yet: still says what's going on")
        check(LaunchPhase.storeUpdateHint(.epic, speed: "18 MB/s").contains("18 MB/s"), "the speed on the second line")
        check(LaunchPhase.storeUpdateHint(.gog).contains("GOG"), "before the speed is known: still whose update it is")
        check(DownloadRate.label(speed: nil, secondsLeft: 60) == nil, "no speed reported: nothing to say")
        check(DownloadRate.label(speed: 0, secondsLeft: 60) == nil, "standing still is no speed")
        check(DownloadRate.label(speed: 2_000_000, secondsLeft: nil)?.hasSuffix("/s") == true, "the speed alone while the time isn't known")
        check(DownloadRate.label(speed: 2_000_000, secondsLeft: 600)?.contains("·") == true, "speed and time left")
    }

    /// The way back: the curtain goes only once Nightforge is in front on the page the player comes
    /// back to (the monitor test on 1.11.: Home showed for a moment before the game's page).
    static func wayBack() {
        let detail = Route.detail(gameID: "steam:50130", from: .home)
        check(LibraryModel.mayUncover(active: true, windowShown: true, page: detail, target: detail), "in front, on the game's page: uncovered")
        check(!LibraryModel.mayUncover(active: true, windowShown: true, page: .home, target: detail), "still on Home: the curtain waits for the page")
        check(!LibraryModel.mayUncover(active: false, windowShown: true, page: detail, target: detail), "not in front yet: waits")
        check(!LibraryModel.mayUncover(active: true, windowShown: false, page: detail, target: detail), "its window on another Space: waits")
    }

    /// The curtain's line follows the start: its own step while it has one, then the game's.
    /// Steam's patience before a start (F3, 21.11.2026): a new Mac's Steam took 40–45 s to sign in, was restarted at
    /// 45 s, then again for D3DMetal's settings, and "Stuck?" came while Nightforge itself still waited.
    static func steamPatience() {
        typealias M = LibraryModel
        func step(_ signedIn: Bool = false, running: Bool = true, waited: TimeInterval, quiet: TimeInterval = 2) -> M.SteamSignInStep {
            M.steamSignInStep(signedIn: signedIn, running: running, waited: waited, quietFor: quiet)
        }
        check(step(true, waited: 3) == .signedIn, "signed in: on")
        check(step(waited: 46) == .wait && step(waited: 90) == .wait && step(waited: M.steamSignInPatience - 1) == .wait,
              "still coming along at 46 s and at 90 s (the new Mac's 40–45 s): no restart")
        check(step(waited: M.steamSignInPatience) == .stuck, "two minutes without signing in: stuck")
        check(step(running: false, waited: M.steamGonePatience) == .stuck && step(running: false, waited: 5) == .wait,
              "no Steam process after a few seconds: stuck")
        check(step(waited: 50, quiet: M.steamQuietPatience) == .stuck && step(waited: 30, quiet: 60) == .wait,
              "nothing in its logs for 45 s, once it had 45 s: stuck; earlier not yet")
        check(M.steamSignInPatience >= 120, "two minutes on a new Mac")
        // One restart per start.
        check(M.restartsSteamForStart(environmentChanged: true, stuck: false, running: true, gamesRunning: false),
              "the game's settings need Steam's environment: one restart")
        check(M.restartsSteamForStart(environmentChanged: true, stuck: true, running: true, gamesRunning: false)
              && M.restartsSteamForStart(environmentChanged: false, stuck: true, running: false, gamesRunning: false),
              "stuck, with or without new settings: one restart, the same")
        check(!M.restartsSteamForStart(environmentChanged: false, stuck: false, running: true, gamesRunning: false),
              "a Steam that came along, nothing new: none")
        check(!M.restartsSteamForStart(environmentChanged: true, stuck: false, running: true, gamesRunning: true)
              && !M.restartsSteamForStart(environmentChanged: true, stuck: false, running: false, gamesRunning: false),
              "settings only: not with a Windows game in its session, nor with no Steam running")
        // "Stuck?" counts from the end of Nightforge's own work.
        for phase in [LaunchPhase.signingIn, .signingInAgain, .steamCloudSync, .restartingSteam, .restartingSteamForGame, .startingSteam,
                      .savingToCloud, .settingUp, .settingUpDotNet, .steamNotResponding] {
            check(M.phaseExplainsWait(phase), "\(phase) explains the wait: no \"Stuck?\" meanwhile")
        }
        check(!M.phaseExplainsWait(nil) && !M.phaseExplainsWait(.updating(0.4)) && !M.phaseExplainsWait(.syncingSaves)
              && !M.phaseExplainsWait(.signInInSteamWindow), "none, an update, Epic's or GOG's saves, the player's sign-in: counted as before")
        // What "comes along" is read from: the newest change in Steam's logs.
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("steam-quiet-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        check(Engine.steamLogsQuiet(steamRoot: root) == .infinity, "no logs: quiet")
        let logs = root.appendingPathComponent("logs", isDirectory: true)
        try? fm.createDirectory(at: logs, withIntermediateDirectories: true)
        let now = Date()
        for (name, ago) in [("connection_log.txt", 70.0), ("console_log.txt", 8.0)] {
            let file = logs.appendingPathComponent(name)
            fm.createFile(atPath: file.path, contents: Data("x".utf8))
            try? fm.setAttributes([.modificationDate: now.addingTimeInterval(-ago)], ofItemAtPath: file.path)
        }
        check(abs(Engine.steamLogsQuiet(steamRoot: root, now: now) - 8) < 0.5, "the newest of its logs counts")
    }

    static func curtainLines() {
        func line(_ phase: String? = nil, shaders: Bool = false, runs: Bool = false) -> String? {
            LibraryModel.curtainStatus(phase: phase, shaders: shaders, gameRuns: runs)
        }
        check(line() == nil, "nothing known yet: no line, the light on the seam")
        check(line("Sign in in the Steam window") == "Sign in in the Steam window", "a line the start has (LaunchPhase.curtainTitle), from the first look on")
        check(line("Starting again with WineD3D …", runs: true) == "Starting again with WineD3D …", "a step wins over the game's")
        check(line(runs: true) == nil, "the game runs, no window yet: no line")
        check(line(shaders: true, runs: true) == nil, "its first start with these graphics: no line either (the sentence comes after a minute)")
        check(LibraryModel.curtainStatus(phase: "Starting Steam …", shaders: false, gameRuns: true, asks: true)
              == L10n.t("The game is asking something"), "a question on it: said, before any step, one line")
        // The pad's buttons in their own line, not in the sentence (the rule of 15.11.2026).
        let pad = PadSymbols()
        check(LibraryModel.curtainButtons(asks: true, errorBox: false, macOSAsks: false, pad: pad).map(\.symbol) == [pad.confirm, pad.back]
              && LibraryModel.curtainDetail(sentence: nil, asks: true, pad: true) == nil,
              "with a pad and the helper: confirm and cancel as buttons, no sentence")
        check(LibraryModel.curtainButtons(asks: true, errorBox: false, macOSAsks: false, pad: nil).isEmpty
              && LibraryModel.curtainDetail(sentence: nil, asks: true, pad: false) == L10n.t("Answer with the mouse or trackpad."),
              "without one: how to answer, in a sentence")
        check(LibraryModel.curtainButtons(asks: true, errorBox: false, macOSAsks: true, pad: pad).isEmpty
              && LibraryModel.curtainButtons(asks: false, errorBox: false, macOSAsks: false, pad: pad).isEmpty,
              "macOS takes only the mouse; no question, no buttons")
        check(LibraryModel.curtainStatus(phase: "Starting Steam …", shaders: false, gameRuns: true, asks: true,
                                         macOSAsks: true)
              == L10n.t("macOS is asking for permission"),
              "macOS asks: said, before the game's question and any step")
        func detail(_ sentence: String? = nil, asks: Bool = false, pad: Bool = false, macOSAsks: Bool = false, firstTime: Bool = false) -> String? {
            LibraryModel.curtainDetail(sentence: sentence, asks: asks, pad: pad, macOSAsks: macOSAsks, firstTime: firstTime)
        }
        check(detail() == nil, "nothing to add")
        check(detail(macOSAsks: true) == L10n.t("Answer with the mouse or trackpad."), "macOS asks: how to answer")
        check(detail("Its window is open.") == "Its window is open.", "the start's sentence")
        check(detail("Its window is open.", asks: true, pad: true) == nil, "under a question it waits for, with the pad's buttons: no sentence")
        check(detail(firstTime: true) == LaunchPhase.firstTimeSentence && detail("x", firstTime: true) == "x", "a long first start: its sentence, after the start's own")
        check(LibraryModel.curtainDetail(sentence: nil, asks: false, firstTime: true, macOSUpdated: true) == LaunchPhase.macOSUpdateSentence
              && LibraryModel.curtainDetail(sentence: nil, asks: false, macOSUpdated: true) == nil,
              "after a macOS update that's what it says, and only at a long wait")
        // A long first start's sentence only after a minute, and only for what's done once.
        let wait = LaunchPhase.firstTimeAfter
        check(!LibraryModel.longFirstTime(phase: .settingUp, repair: nil, shaders: false, waited: wait - 1)
              && LibraryModel.longFirstTime(phase: .settingUp, repair: nil, shaders: false, waited: wait)
              && LibraryModel.longFirstTime(phase: .settingUpWindowsParts("vcredist"), repair: nil, shaders: false, waited: 90)
              && LibraryModel.longFirstTime(phase: nil, repair: .settingUp, shaders: false, waited: 90)
              && LibraryModel.longFirstTime(phase: nil, repair: nil, shaders: true, waited: 90), "Windows parts, the repair's piece, shaders: after a minute")
        check(!LibraryModel.longFirstTime(phase: .startingSteam, repair: nil, shaders: false, waited: 300)
              && !LibraryModel.longFirstTime(phase: .restartingSteam, repair: nil, shaders: true, waited: 300)
              && !LibraryModel.longFirstTime(phase: nil, repair: nil, shaders: false, waited: 300), "a long wait that isn't a first time: nothing")
        // A sentence only where the player has a window to answer in.
        check(LibraryModel.curtainSentence(phase: .startingSteam, repair: nil, confirming: false) == nil
              && LibraryModel.curtainSentence(phase: .signingIn, repair: nil, confirming: false) == nil
              && LibraryModel.curtainSentence(phase: .updating(0.4), repair: nil, confirming: false) == nil, "no why on the curtain")
        check(LibraryModel.curtainSentence(phase: .settingUpWindowsParts("vcredist"), repair: nil, confirming: false) == nil
              && LibraryModel.curtainSentence(phase: .signInInSteamWindow, repair: nil, confirming: false) == L10n.t("Its window is open."),
              "a window to answer in; setting up says nothing at once")
        check(LibraryModel.curtainSentence(phase: nil, repair: .onceMore, confirming: false) == nil
              && LibraryModel.curtainSentence(phase: .startingSteam, repair: .gaveUp, confirming: false) == LaunchRepair.gaveUp.detail,
              "a try is silent, the end is said even with a phase standing")
        check(LibraryModel.curtainSentence(phase: nil, repair: .gaveUp, confirming: false) == LaunchRepair.gaveUp.detail
              && LibraryModel.curtainSentence(phase: .startingSteam, repair: nil, confirming: true) == LaunchPhase.confirmHint,
              "the honest end; Steam's question before the start")
        check(LibraryModel.curtainHint(progress: 0.4, speed: "18 MB/s", launchHint: LaunchPhase.updating(0.4).curtainSentence) == "18 MB/s"
              && LibraryModel.curtainHint(progress: 0.4, speed: nil, launchHint: LaunchPhase.updating(0.4).curtainSentence) == nil,
              "an update: its bar and its speed, no sentence")
    }

    /// The loading screen's N: drawn at the screen's scale, its seam left out for the layer on top.
    static func brandArt() {
        let unit: CGFloat = 0.5
        let size = CGSize(width: BrandArt.glyphSize.width * unit, height: BrandArt.glyphSize.height * unit)
        func picture(seam: Bool) -> CGImage? {
            BrandArt.image(size: size, scale: 2) { BrandArt.drawMark($0, origin: .zero, scale: unit, seam: seam, glow: 2 * unit) }
        }
        guard let lit = picture(seam: true), let dark = picture(seam: false) else {
            check(false, "the N drawn")
            return
        }
        check(lit.width == 332 && lit.height == 440, "twice the points in pixels (\(lit.width)×\(lit.height))")
        // Halfway along the seam, (49, 170) → (332, 440) in the design: blue light, or none.
        func blue(_ image: CGImage) -> Int {
            let point = CGPoint(x: (49 + 332) / 2 * unit * 2, y: (170 + 440) / 2 * unit * 2)
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: -point.x, y: point.y - CGFloat(image.height) + 1, width: CGFloat(image.width), height: CGFloat(image.height)))
            return Int(pixel[2]) - Int(pixel[0])
        }
        check(blue(lit) > blue(dark) + 30, "seam: false leaves the light to the layer on top (\(blue(lit)) against \(blue(dark)))")
    }

    /// A stand-in game: a shell named like a Windows game, which shrugs off SIGTERM, and its child.
    static func standIn() {
        let marker = #"\steamapps\common\Stand In Game\"#
        let name = #"C:\Program Files (x86)\Steam\steamapps\common\Stand In Game\StandIn.exe"#
        let game = Process()
        game.executableURL = URL(fileURLWithPath: "/bin/bash")
        game.arguments = ["-c", "exec -a '\(name)' /bin/bash -c 'trap \"\" TERM; while :; do /bin/sleep 1; done'"]
        // A Wine session process under it, which must outlive the game.
        let session = Process()
        session.executableURL = URL(fileURLWithPath: "/bin/bash")
        session.arguments = ["-c", "exec -a '/tmp/standin/bin/wineserver' /bin/sleep 30"]
        guard (try? game.run()) != nil, (try? session.run()) != nil else {
            check(false, "the stand-in started")
            return
        }
        // Never left behind, whatever the checks find: it shrugs off SIGTERM and may be paused, so SIGKILL
        // by its own number (3.11.: with ps hanging, the list was empty, nothing ended it, the test waited for good).
        defer {
            kill(game.processIdentifier, SIGKILL)
            kill(session.processIdentifier, SIGKILL)
        }
        Thread.sleep(forTimeInterval: 0.6)
        // The process list: the stand-ins and what they started, each asked for by its own pid.
        FakeProcesses.install { FakeProcesses.rows(of: [game.processIdentifier, session.processIdentifier], descendants: true) }
        defer { FakeProcesses.installEmpty() }

        let pids = GameProcesses.targets(windows: marker, mac: nil, in: GameProcesses.table())
        check(pids.contains(game.processIdentifier), "the stand-in is found by its folder")
        check(pids.count >= 2, "with the child it started (\(pids))")
        check(!pids.contains(session.processIdentifier), "a wineserver is never the game's")

        // Paused under the overlay, and on again.
        for pid in pids { kill(pid, SIGSTOP) }
        Thread.sleep(forTimeInterval: 0.2)
        check(GameProcesses.stopped(game.processIdentifier), "paused (SIGSTOP)")
        for pid in pids { kill(pid, SIGCONT) }
        Thread.sleep(forTimeInterval: 0.2)
        check(!GameProcesses.stopped(game.processIdentifier) && GameProcesses.alive(game.processIdentifier), "running on (SIGCONT)")

        // Quit while paused: it ignores SIGTERM like a hung game, so SIGKILL ends it after the patience.
        kill(game.processIdentifier, SIGSTOP)
        let started = Date()
        GameProcesses.end(pids, patience: 1)
        let took = Date().timeIntervalSince(started)
        check(!GameProcesses.alive(game.processIdentifier), "ended, though it ignored SIGTERM and was paused")
        check(took >= 1 && took < 4, "after the patience, not before or long after (\(String(format: "%.1f", took)) s)")
        check(GameProcesses.alive(session.processIdentifier), "the Wine session lives on")
        if GameProcesses.alive(game.processIdentifier) { kill(game.processIdentifier, SIGKILL) }
        let until = Date().addingTimeInterval(5)
        while game.isRunning, Date() < until { Thread.sleep(forTimeInterval: 0.05) }
        check(!game.isRunning && game.terminationReason == .uncaughtSignal && game.terminationStatus == SIGKILL,
              "it took SIGKILL (\(game.isRunning ? "still running" : String(game.terminationStatus)))")
        bareName()
    }

    /// A program by its bare name in its game's folder, as Control's launcher starts it (2.11.): found
    /// by its working folder, the way Wine gives it one.
    static func bareName() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("standin-\(getpid())/Epic Games/Bare Game/bin")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()) }
        let game = Process()
        game.executableURL = URL(fileURLWithPath: "/bin/bash")
        game.currentDirectoryURL = folder
        game.arguments = ["-c", "exec -a 'BareGame_DX11.exe -AUTH_LOGIN=unused' /bin/sleep 5"]
        guard (try? game.run()) != nil else { return check(false, "the bare stand-in started") }
        defer { game.terminate() }
        Thread.sleep(forTimeInterval: 0.4)
        FakeProcesses.install { FakeProcesses.rows(of: [game.processIdentifier]) }
        defer { FakeProcesses.installEmpty() }
        let table = GameProcesses.table()
        let entry = table.first { $0.pid == game.processIdentifier }
        check(entry?.cwd?.lowercased().hasSuffix("/epic games/bare game/bin") == true, "its working folder is read (\(entry?.cwd ?? "none"))")
        let marker = #"\Epic Games\Bare Game\"#
        check(GameProcesses.running([marker.lowercased(): "epic:bare"], in: table)["epic:bare"] == game.processIdentifier,
              "the bare program counts as the game running")
        check(GameProcesses.targets(windows: marker, mac: nil, in: table) == [game.processIdentifier], "and as the game's process")
    }
}

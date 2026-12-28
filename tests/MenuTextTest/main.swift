// Draws Nightforge's menu in a game, a game's quick menu and the update list in the text sizes of a MacBook and a TV, in German
// and English, and checks that no button's words are cut off: tests/MenuTextTest/run.sh. The pictures: $NIGHTFORGE_RENDER_OUT
// (a folder outside the repository), if set.
import AppKit
import Foundation
import SwiftUI

@MainActor var failures = 0
@MainActor func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        failures += 1
        print("✗ \(message)")
    }
}

/// How wide a line of `text` is as `.font(size:weight:)` draws it at `scale`.
@MainActor func width(of text: String, _ size: CGFloat, _ weight: NSFont.Weight, scale: CGFloat) -> CGFloat {
    (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: TextScale.size(size, scale: scale), weight: weight)]).width
}

@MainActor func inEachLanguage(_ draw: @MainActor (AppLanguage) async -> Void) async {
    for language in [AppLanguage.german, .english] {
        UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
        await draw(language)
    }
    UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
}

/// Nightforge's menu over a game: on a TV, a MacBook and a small TV mode.
@MainActor func overlay() async {
    let places: [(name: String, size: CGSize, seat: OverlaySeat, scales: [CGFloat])] = [
        ("tv", screen, .sofa, [TextLevels.tv, TextLevels.tvLarger]),
        ("tv-720", CGSize(width: 1280, height: 720), .sofa, [TextLevels.tv, TextLevels.tvLarger]),
        ("macbook", CGSize(width: 1512, height: 982), .desk, [TextLevels.normal, TextLevels.larger]),
    ]
    await inEachLanguage { language in
        for place in places {
            for scale in place.scales {
                for step in [OverlayStep.menu, .confirmQuit] {
                    let state = GameOverlay.State()
                    state.game = "Warhammer 40,000: Space Marine 2"
                    state.seat = place.seat
                    state.step = step
                    state.context = OverlayContext(stillness: .paused,
                                                   pads: [ControllerStatus(name: "DualSense", battery: 0.8)])
                    state.context.platform = .windows
                    state.context.graphics = .dxmt
                    state.context.volume = SystemVolume.State(volume: 0.5, muted: true, canMute: true)
                    state.context.hud = OverlayHUD(shown: false, reach: .live)
                    state.context.screenRecording = true
                    let what = "menue-im-spiel-\(place.name)-\(step)-\(scale)-\(language.rawValue)"
                    if place.name == "tv-720" {
                        // Everything at once on the smallest screen: the menu has no list that scrolls.
                        state.context.download = OverlayDownload(name: "Kingdom Come: Deliverance II", fraction: 0.42, secondsLeft: 5_400)
                        state.context.changed = "frames"
                        state.lateController = true
                        state.soundStaysOn = "MacBook Pro-Lautsprecher"
                    }
                    let result = await draw(OverlayView(state: state), scale: scale, dialog: false, picture: what, size: place.size)
                    let buttons = step == .menu
                        ? [("overlay.continue", "Continue Playing"), ("overlay.quit", "Quit Game"), ("overlay.nightforge", "Go to Nightforge")]
                        : [("overlay.cancel", "Cancel"), ("overlay.confirmQuit", "Quit Game")]
                    let m = OverlayMetrics(height: place.size.height, seat: place.seat)
                    for (id, title) in buttons {
                        guard let frame = result.controls[id] else { check(false, "\(what): \(id) is there"); continue }
                        // The words, as small as they may get, and the room beside them.
                        let (give, beside) = step == .menu ? (OverlayMetrics.give, OverlayRow.inset(m)) : (OverlayPair.give, m(18))
                        let words = width(of: L10n.t(title), m.text(24), .semibold, scale: m.textScale(scale)) * give + 2 * beside
                        check(words <= frame.width, "\(what): “\(L10n.t(title))” is cut off: \(words) in \(frame.width)")
                        check(frame.maxX <= place.size.width && frame.maxY <= place.size.height, "\(what): \(id) is on the screen: \(frame)")
                    }
                    guard step == .menu else { continue }
                    // One list, none over another, and only as wide and tall as it has to be.
                    let rows = OverlayRules.ways(lateController: state.lateController).filter { $0 != "overlay.nightforge" && $0 != "overlay.quit" }
                        + OverlayTiles.stops(in: state.context) + ["overlay.nightforge", "overlay.quit"]
                    check(Set(result.controls.keys) == Set(rows), "\(what): every row is there: \(result.controls.keys.sorted())")
                    for (above, below) in zip(rows, rows.dropFirst()) {
                        guard let a = result.controls[above], let b = result.controls[below] else { continue }
                        check(a.maxY <= b.minY + 0.5, "\(what): \(above) ends above \(below): \(a.maxY), \(b.minY)")
                    }
                    if place.name == "tv", scale == TextLevels.tv, let last = result.controls["overlay.quit"] {
                        check(last.maxY < place.size.height * 0.6 && last.width < place.size.width * 0.25, "\(what): slim, the game in view: \(last)")
                    }
                }
            }
        }
    }
}

/// The menu at its fullest, for the picture and the top line: four controllers, a game on its own values, a download, the HUD on.
@MainActor func fullOverlay() async {
    for (scale, pads) in [(TextLevels.tv, 1), (TextLevels.tv, 4), (TextLevels.tvLarger, 2)] {
        let state = GameOverlay.State()
        state.game = "God of War Ragnarök"
        state.seat = .sofa
        state.context = OverlayContext(stillness: .paused,
                                       pads: (0..<pads).map { ControllerStatus(name: "Controller \($0)", battery: 0.9 - Float($0) * 0.25) })
        state.context.platform = .windows
        state.context.graphics = .d3dmetal
        state.context.preset = pads == 1 ? .automatic : .custom
        state.context.volume = SystemVolume.State(volume: 0.6, muted: false, canMute: true)
        state.context.hud = OverlayHUD(shown: pads != 4, reach: pads == 1 ? .nextStart : .line)
        state.context.changed = "hud"
        state.context.screenRecording = true
        state.context.shotNote = pads == 2 ? L10n.t("Saved in “%@”", "Schreibtisch") : nil
        state.context.download = OverlayDownload(name: "Kingdom Come: Deliverance II", fraction: 0.42, secondsLeft: 5_400)
        let what = "menue-voll-\(scale)-\(pads)"
        let result = await draw(OverlayView(state: state), scale: scale, dialog: false, picture: what, size: screen)
        let m = OverlayMetrics(height: screen.height, seat: .sofa)
        let room = m.bar(screenWidth: screen.width, textScale: scale) - 2 * (m(28) + OverlayRow.inset(m)) - m(16)
            - width(of: "22:22", m.text(20), .medium, scale: m.textScale(scale))
        let badges = NSHostingView(rootView: OverlayPadBadges(pads: state.context.pads, percent: false, metrics: m)
            .environment(\.textScale, m.textScale(scale))).fittingSize.width
        check(badges <= room, "\(what): the batteries stay beside the clock: \(badges) in \(room)")
        check((result.controls["overlay.frames"] != nil) == (pads == 1), "\(what): the pad passes a choice it can't change")
    }
}

/// A game's quick menu, with every entry an installed game can have.
@MainActor func quickMenu() async {
    try? FileManager.default.removeItem(at: ModelWorld.steamapps)
    try? FileManager.default.createDirectory(at: ModelWorld.steamapps, withIntermediateDirectories: true)
    let model = LibraryModel()
    ModelWorld.steamGame(12, "Valheim", lastPlayed: 1_700_000_012)
    await ModelWorld.scan(model)
    model.goLibrary()
    model.openQuickMenu(at: 0)
    guard let game = model.quickMenuGame else { return check(false, "the quick menu is open") }
    await inEachLanguage { language in
        for (window, scales) in [(CGSize(width: 830, height: 640), [TextLevels.normal, TextLevels.larger]), (CGSize(width: 1280, height: 720), [TextLevels.tv, TextLevels.tvLarger])] {
            for scale in scales {
                let what = "schnellmenue-\(scale)-\(language.rawValue)"
                let result = await draw(GameMenuLayer(anchor: nil).environmentObject(model), scale: scale, dialog: false, picture: what, size: window)
                check(result.controls.count == model.menuActions(for: game).count, "\(what): every entry is there")
                for (id, frame) in result.controls {
                    check(frame.minX >= 0 && frame.minY >= 0 && frame.maxX <= window.width && frame.maxY <= window.height, "\(what): \(id) is inside the window: \(frame)")
                }
            }
        }
    }
    model.closeQuickMenu()
}

/// The update list under its ring, with a long name, a size and a percent beside "Cancel".
@MainActor func updates() async {
    let model = LibraryModel()
    let steam = { (id: Int) in GameID(provider: .steam, id: String(id)) }
    // A board of its own: the model keeps its own in step with its library, which is empty here.
    let board = UpdatesBoard()
    board.show(UpdatesList(
        loading: [.init(id: steam(1), name: "Warhammer 40,000: Space Marine 2", size: 45_600_000_000, percent: 38, canCancel: true)],
        waiting: [.init(id: steam(2), name: "Kingdom Come: Deliverance II", canCancel: true), .init(id: steam(3), name: "Valheim")],
        done: [.init(id: steam(4), name: "Hellblade: Senua's Sacrifice")]))
    await inEachLanguage { language in
        for (size, scale) in [(CGSize(width: 1280, height: 800), TextLevels.normal), (screen, TextLevels.tvLarger)] {
            let what = "update-liste-\(scale)-\(language.rawValue)"
            let panel = UpdatesPanel(board: board).padZone(.panel).environmentObject(model)
            let result = await draw(panel, scale: scale, dialog: true, picture: what, size: size)
            check(result.dialog.width > 0 && result.dialog.maxX <= size.width && result.dialog.maxY <= size.height,
                  "\(what): inside the window: \(result.dialog)")
            check(result.controls.count == 6, "\(what): four rows and two “Cancel”: \(result.controls.keys.sorted())")
            for (id, frame) in result.controls {
                check(frame.minX >= result.dialog.minX - 1 && frame.maxX <= result.dialog.maxX + 1, "\(what): \(id) reaches past the list: \(frame)")
            }
        }
    }
}

@main struct Main {
    static func main() async {
        await ModelWorld.begin()
        DialogRoom.assumedWindow = screen
        await overlay()
        await fullOverlay()
        await quickMenu()
        await updates()
        await MainActor.run {
            if failures == 0 { print("✓ Menus in every text size, German and English: nothing cut off") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}

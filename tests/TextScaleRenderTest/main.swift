// Draws the views a TV player sees most at 1920 × 1080 in each text size and checks that the controls stay inside their dialog:
// tests/TextScaleRenderTest/run.sh. The pictures: $NIGHTFORGE_RENDER_OUT (a folder outside the repository), if set.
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

let screen = CGSize(width: 1920, height: 1080)
let levels: [(name: String, scale: CGFloat)] = [
    ("1.00", TextLevels.normal), ("1.18", TextLevels.larger), ("tv-1.35", TextLevels.tv), ("tv-1.60", TextLevels.tvLarger),
]

/// What a drawing found out about its dialog.
@MainActor final class Measure: ObservableObject {
    var dialog: CGRect = .zero
}

@MainActor func renderFolder() -> URL? {
    guard let path = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"], !path.isEmpty else { return nil }
    let url = URL(fileURLWithPath: path, isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Draws `content` over the night colour in a 1920 × 1080 window off screen and returns the controls' frames
/// (top left origin) and the dialog's, as measured.
@MainActor func draw<V: View>(_ content: V, scale: CGFloat, dialog: Bool, picture: String) async -> (controls: [String: CGRect], dialog: CGRect) {
    let measure = Measure()
    let root = ZStack {
        Theme.night
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { measure.dialog = $0 }
    }
    .frame(width: screen.width, height: screen.height)
    .coordinateSpace(name: "root")
    .font(size: 13)
    .environment(\.textScale, scale)
    .environment(\.reduceMotion, true)
    .preferredColorScheme(.dark)

    let window = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: screen.width, height: screen.height),
                          styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    window.contentView = host
    window.orderFrontRegardless()
    defer {
        PadFocus.shared.clear()
        window.orderOut(nil)
        window.contentView = nil
    }
    for _ in 0..<12 {
        try? await Task.sleep(for: .milliseconds(40))
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    if let folder = renderFolder(), let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(picture + ".png"))
    }
    var controls: [String: CGRect] = [:]
    for (id, frame) in PadFocus.shared.frames(in: window) {
        controls[id] = CGRect(x: frame.minX, y: screen.height - frame.maxY, width: frame.width, height: frame.height)
    }
    return (controls, measure.dialog)
}

/// Every control inside the dialog from left to right (a pixel of play for rounding).
@MainActor func checkFits(_ result: (controls: [String: CGRect], dialog: CGRect), _ what: String) {
    let box = result.dialog.insetBy(dx: -1, dy: 0)
    check(result.dialog.width > 0 && result.dialog.width <= screen.width, "\(what): the dialog has a width within the screen: \(result.dialog.width)")
    check(result.dialog.minX >= 0 && result.dialog.maxX <= screen.width, "\(what): the dialog is inside the screen: \(result.dialog)")
    check(result.dialog.height <= screen.height, "\(what): the dialog is not taller than the screen: \(result.dialog.height)")
    check(!result.controls.isEmpty, "\(what): the controls are there")
    for (id, frame) in result.controls.sorted(by: { $0.key < $1.key }) where frame.width > 0 {
        check(frame.minX >= box.minX && frame.maxX <= box.maxX, "\(what): \(id) reaches past the dialog: \(frame) in \(result.dialog)")
    }
}

@MainActor func optionsSheet() async {
    let model = LibraryModel()
    ModelWorld.steamGame(220_240, "Far Cry® 3 · Blood Dragon Classic Edition")
    await ModelWorld.scan(model)
    guard let game = model.allGames.first else { check(false, "a game for the options"); return }
    // "Custom" starts with Advanced open.
    var options = GameOptions()
    options.preset = .custom
    GameOptionsStore.save(options, for: game.gameID)
    for level in levels {
        let sheet = GameOptionsSheet(game: game, insight: nil, report: {})
        let result = await draw(sheet, scale: level.scale, dialog: true, picture: "grafik-erweitert-\(level.name)")
        checkFits(result, "options with Advanced open at \(level.name)")
        check(result.controls.keys.contains { $0.hasPrefix("options.frameLimit") }, "Advanced is open at \(level.name): the frame limit shows")
    }
}

/// The widest rows an options sheet can hold (every layer, every frame limit, the longest "Automatic" labels),
/// in a dialog of the options' own width.
@MainActor func widestRows() async {
    let layers = ["Automatisch (D3DMetal 4)", "DXMT", "DXVK", "D3DMetal", "WineD3D", "Direkt"]
    let limits = ["Automatisch (120 FPS)", "Aus", "30", "40", "60", "90", "120", "144"]
    for level in levels {
        let dialog = GlassDialog("Far Cry® 3", id: "widest", width: 520) {
            Segmented(options: layers.map { ($0, $0, nil) }, selection: layers[0], id: "widest.layers") { _ in }
            Segmented(options: limits.map { ($0, $0, nil) }, selection: limits[0], id: "widest.limits") { _ in }
        }
        let result = await draw(dialog, scale: level.scale, dialog: true, picture: "breiteste-zeilen-\(level.name)")
        checkFits(result, "the widest rows at \(level.name)")
    }
    // A narrow window: the rows wrap onto lines instead of going past the edge.
    DialogRoom.assumedWindow = CGSize(width: 700, height: 1080)
    let dialog = GlassDialog("Far Cry® 3", id: "narrow", width: 520) {
        Segmented(options: layers.map { ($0, $0, nil) }, selection: layers[0], id: "narrow.layers") { _ in }
    }
    let narrow = await draw(dialog, scale: TextLevels.tvLarger, dialog: true, picture: "schmales-fenster-tv-1.60")
    checkFits(narrow, "a window of 700 points wide")
    check(narrow.dialog.width <= 620, "the dialog stays within that window: \(narrow.dialog.width)")
    let lines = Set(narrow.controls.values.map { Int($0.minY) })
    check(lines.count > 1, "the row wraps onto more than one line: \(lines.count)")
    DialogRoom.assumedWindow = screen
}

@MainActor func settings() async {
    let model = LibraryModel()
    await ModelWorld.scan(model)
    for tab in [SettingsView.Tab.general, .advanced] {
        for level in levels {
            let view = SettingsView(tab: tab).environmentObject(model)
            let result = await draw(view, scale: level.scale, dialog: true, picture: "einstellungen-\(tab)-\(level.name)")
            checkFits(result, "settings \(tab) at \(level.name)")
        }
    }
}

/// The power sheet in each of its states (board docs/entwuerfe/powermenue, variant A): its lines, during a download, with
/// a controller's console line, and its question.
@MainActor func powerSheet() async {
    let model = LibraryModel()
    await ModelWorld.scan(model)
    for level in levels {
        let result = await draw(PowerSheet().environmentObject(model), scale: level.scale, dialog: true, picture: "ein-aus-\(level.name)")
        checkFits(result, "power sheet at \(level.name)")
        let rows = ["power.sleep", "power.restart", "power.quit"].compactMap { result.controls[$0] }
        check(rows.count == 3 && zip(rows, rows.dropFirst()).allSatisfy { $0.maxY <= $1.minY }, "power sheet at \(level.name): three lines, one below the other")
        check(result.controls["power.consoleMode"] == nil, "no controller and no console mode: no line for it")
    }
    for entry in PowerMenu.Entry.allCases where entry.asks {
        model.pendingPower = entry
        let result = await draw(PowerSheet().environmentObject(model), scale: 1, dialog: true, picture: "ein-aus-frage-\(entry)")
        checkFits(result, "power sheet's question \(entry)")
        check(result.controls["power.cancel"] != nil && result.controls["power.confirm"] != nil && result.controls["power.sleep"] == nil,
              "\(entry): its question in place of the lines")
    }
}

/// The switch grows with the text (a fixed 46 × 26 pt looked tiny beside a TV's 1.6-fold type), and Settings'
/// choices (Language, After Launch) become a row of pad-reachable buttons on a TV, a pop-up menu on a Mac.
@MainActor func controlSizes() async {
    var heights: [String: CGFloat] = [:]
    for level in levels {
        let probe = HStack(spacing: 30) {
            GlassSwitch(isOn: true, toggle: {}).padFocus("probe.switch", activate: {})
            GlassSwitch(isOn: false, toggle: {}).padFocus("probe.switchOff", activate: {})
            Toggle("Tick", isOn: .constant(true)).toggleStyle(GlassCheckboxStyle()).frame(width: 200).padFocus("probe.box", activate: {})
        }
        let result = await draw(probe, scale: level.scale, dialog: false, picture: "schalter-\(level.name)")
        guard let height = result.controls["probe.switch"]?.height else { check(false, "the switch is there at \(level.name)"); continue }
        heights[level.name] = height
        check(abs(height - 26 * level.scale) < 1.5, "the switch at \(level.name) is 26 pt × the text size: \(height)")
        if let box = result.controls["probe.box"] {
            check(box.height >= 18 * level.scale - 1.5, "the tick box at \(level.name) grows with the text: \(box.height)")
        }
    }
    if let small = heights["1.00"], let large = heights["tv-1.60"] {
        check(large >= small * 1.5, "the switch at 1.6 is clearly larger than at 1.0: \(large) against \(small)")
    }

    let model = LibraryModel()
    await ModelWorld.scan(model)
    for level in levels {
        let view = SettingsView(tab: .general).environmentObject(model)
        let result = await draw(view, scale: level.scale, dialog: true, picture: "einstellungen-auswahl-\(level.name)")
        let segments = result.controls.keys.filter { $0.hasPrefix("settings.language.") }
        if level.scale > TextLevels.larger {
            check(segments.count == AppLanguage.allCases.count, "Language is a row of buttons at \(level.name): \(segments.count)")
            if let first = result.controls["settings.language.0"] {
                check(first.height >= (26 + 13 * (level.scale - 1) * 1.25) - 1.5, "a Language button grows with the text at \(level.name): \(first.height)")
            }
        } else {
            check(segments.isEmpty && result.controls.keys.contains("settings.language"), "Language stays a pop-up menu at \(level.name)")
        }
    }
}

@MainActor func library() async {
    let model = LibraryModel()
    for (id, name) in [(10, "Far Cry® 3"), (11, "Dead Island 2"), (12, "Valheim"), (13, "Overwatch 2")] {
        ModelWorld.steamGame(id, name, lastPlayed: 1_700_000_000 + id)
    }
    await ModelWorld.scan(model)
    for level in levels {
        let view = LibraryView().environmentObject(model)
        let result = await draw(view, scale: level.scale, dialog: false, picture: "bibliothek-\(level.name)")
        check(!result.controls.isEmpty, "library at \(level.name): there are controls")
        // The drawn view's onAppear started none of the app's watchers (they'd go on to this Mac's real processes).
        check(!model.inputStarted, "library at \(level.name): no input, no watcher started by drawing it")
        check(model.steamStartup == nil, "library at \(level.name): no Steam start begun by drawing it")
    }
    // A game's page, with the card beside the title.
    if let game = model.allGames.first {
        for level in levels {
            let card = ThisGameCard(game: game).environmentObject(model)
            let result = await draw(card, scale: level.scale, dialog: true, picture: "spielkarte-\(level.name)")
            checkFits(result, "game card at \(level.name)")
        }
    }
}

@main struct Main {
    static func main() async {
        await ModelWorld.begin()
        DialogRoom.assumedWindow = screen
        await optionsSheet()
        await widestRows()
        await settings()
        await controlSizes()
        await powerSheet()
        await library()
        await MainActor.run {
            if failures == 0 { print("✓ Text sizes 1 – 1.6 at 1080p: nothing past its dialog") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}

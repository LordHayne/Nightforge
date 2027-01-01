// A Mac whose player had Steam for Mac with games before Nightforge (issue 74, 1.1.2027): the first start comes all the same, can
// be skipped, and the Steam card leads to it afterwards. On a made-up Mac, drawn without a window on screen. Pictures:
// $NIGHTFORGE_RENDER_OUT (a folder outside the repository), if set: tests/MacGamesFirstTest/run.sh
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

/// Steam for Mac, signed in, with one installed game.
func steamForMac() {
    let root = MacSteam.root, game = root.appendingPathComponent("steamapps/common/Mac Game/Mac Game.app/Contents", isDirectory: true)
    for folder in [root.appendingPathComponent("config", isDirectory: true), game] {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    try? "\"users\"\n{\n\t\"1\"\n\t{\n\t\t\"AccountName\"\t\t\"player\"\n\t\t\"PersonaName\"\t\t\"Player\"\n\t\t\"MostRecent\"\t\t\"1\"\n\t}\n}\n"
        .write(to: root.appendingPathComponent("config/loginusers.vdf"), atomically: true, encoding: .utf8)
    try? "\"AppState\"\n{\n\t\"appid\"\t\t\"2001\"\n\t\"name\"\t\t\"Mac Game\"\n\t\"StateFlags\"\t\t\"4\"\n\t\"installdir\"\t\t\"Mac Game\"\n\t\"SizeOnDisk\"\t\t\"1000000\"\n}\n"
        .write(to: root.appendingPathComponent("steamapps/appmanifest_2001.acf"), atomically: true, encoding: .utf8)
}

@MainActor func picture(_ model: LibraryModel, _ name: String) async {
    guard let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"] else { return }
    let size = CGSize(width: 1440, height: 900)
    let host = NSHostingView(rootView: LibraryView().environmentObject(model).frame(width: size.width, height: size.height)
        .environment(\.reduceMotion, true).preferredColorScheme(.dark))
    host.sizingOptions = []
    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    try? await Task.sleep(for: .milliseconds(900))
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    host.cacheDisplay(in: host.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    window.contentView = nil
}

/// The Steam card, read again from the files.
@MainActor func steamCard(_ model: LibraryModel) async -> LauncherState {
    model.refreshLaunchers()
    try? await Task.sleep(for: .milliseconds(600))
    return model.launchers.first { $0.provider == .steam } ?? LauncherState(.steam)
}

@main struct Main {
    static func main() async {
        ModelWorld.begin()
        try? FileManager.default.removeItem(at: Engine.steamRoot.appendingPathComponent("steam.exe"))  // never set up
        steamForMac()
        await MainActor.run { UserDefaults.standard.set(AppLanguage.german.rawValue, forKey: AppLanguage.storageKey) }
        await run()
        let failed = await failures
        print(failed == 0 ? "✓ Mac games first: the Windows games can be set up all the same" : "\(failed) failed")
        exit(failed == 0 ? 0 : 1)
    }

    @MainActor static func run() async {
        let model = LibraryModel()
        await ModelWorld.scan(model)
        check(model.allGames.map(\.name) == ["Mac Game"] && model.allGames.allSatisfy { $0.platform == .mac }, "Steam for Mac's game is there: \(model.allGames.map(\.name))")
        check(model.showsFirstStart && model.setup.stage == .welcome, "the first start comes although there is a game")
        await picture(model, "willkommen")
        var card = await steamCard(model)
        check(card.action == .setUp && card.isSignedIn, "the Steam card offers the setup: \(card.account), \(card.actionLabel)")

        check(model.setup.back(hasGames: true), "B leaves the welcome")
        check(!model.showsFirstStart && !model.setup.isActive, "skipped: the library")
        let later = LibraryModel()
        await ModelWorld.scan(later)
        check(!later.showsFirstStart, "… also at the next start of Nightforge")
        later.openLaunchers()
        card = await steamCard(later)
        await picture(later, "steam-karte")
        check(card.action == .setUp, "the card still leads there")
        later.focusLauncherCards()
        check(PadFocus.shared.focused == LauncherState.cardID(.steam), "… and has the highlight: \(PadFocus.shared.focused ?? "none")")

        // Set up, and only Steam for Mac signed in: that says nothing about the Windows games.
        FileManager.default.createFile(atPath: Engine.steamRoot.appendingPathComponent("steam.exe").path, contents: Data())
        card = await steamCard(later)
        check(card.account == .notSignedIn && card.action == .signIn, "Nightforge's Steam without a sign-in: it asks for one, not “\(card.actionLabel)”")
        try? FileManager.default.removeItem(at: Engine.steamRoot.appendingPathComponent("steam.exe"))

        // Last: the setup this begins is queued behind this function and never runs.
        later.perform(.setUp, on: .steam)
        check(later.setup.isActive && later.setup.stage == .checklist && later.showsFirstStart && later.route == .home, "a press begins the setup")
    }
}

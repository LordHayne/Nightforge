// A choice in a game's options is kept however they are closed, only "Cancel" takes it back (on 24.12.2026 60 FPS picked with the
// pad were gone after ○, and God of War started with 30): tests/OptionsKeptTest/run.sh.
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

@MainActor final class Shown: ObservableObject { @Published var sheet = true }

struct Stage: View {
    @ObservedObject var shown: Shown
    let game: Game
    var body: some View {
        ZStack {
            Theme.night
            if shown.sheet { GameOptionsSheet(game: game, insight: nil, report: {}) }
        }
        .frame(width: 1512, height: 982).font(size: 13).environment(\.reduceMotion, true)
    }
}

/// Opens the game's options, presses `ids` one after the other as A on the pad does, and closes them the way ○, Esc or a
/// window that goes away does: the sheet is simply no longer there.
@MainActor func visit(_ game: Game, press ids: [String], meanwhile: () -> Void = {}) async {
    let shown = Shown()
    let host = NSHostingView(rootView: Stage(shown: shown, game: game))
    let window = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: 1512, height: 982), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.orderFrontRegardless()
    func settle() async {
        for _ in 0..<8 {
            try? await Task.sleep(for: .milliseconds(40))
            host.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
        }
    }
    await settle()
    for id in ids {
        PadFocus.shared.focus(id)
        let item = PadFocus.shared.focusedItem(in: window)
        check(item != nil, "\(id) is there")
        item?.activate()
        await settle()
    }
    meanwhile()
    shown.sheet = false
    await settle()
    window.orderOut(nil)
    window.contentView = nil
    PadFocus.shared.clear()
}

@main struct Main {
    static func main() async {
        await ModelWorld.begin()
        await all()
        await MainActor.run {
            if failures == 0 { print("✓ Options: what was picked stays, whichever way they close; Cancel takes it back") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }

    @MainActor static func all() async {
        DialogRoom.assumedWindow = CGSize(width: 1512, height: 982)
        ModelWorld.steamGame(10, "Far Cry 3", lastPlayed: 1_700_000_000)
        let model = LibraryModel()
        await ModelWorld.scan(model)
        guard let game = model.allGames.first(where: \.isInstalled) else { return check(false, "a game") }
        let id = game.gameID, learned = "launchHealth.\(id.key)", store = UserDefaults.standard
        func limit(_ frames: Int) -> String { "options.frameLimit.\(GameOptions.frameLimits.firstIndex(of: frames)! + 1)" }
        func limitNow() -> Int? { GameOptionsStore.load(id).frameLimit }

        var custom = GameOptions()
        custom.preset = .custom  // the expert options are open from the start
        GameOptionsStore.save(custom, for: id)
        store.set(Data("learned".utf8), forKey: learned)

        await visit(game, press: [limit(60)]) { check(limitNow() == 60, "60 is stored at once, not on the way out") }
        check(limitNow() == 60, "closed without Save: 60 stays, got \(limitNow().map(String.init) ?? "nothing")")
        check(store.data(forKey: learned) != nil, "a frame limit leaves what was learned about the game's layer")

        await visit(game, press: [limit(30), "options.cancel"])
        check(limitNow() == 60, "Cancel: 60 as before, got \(limitNow().map(String.init) ?? "nothing")")

        await visit(game, press: [limit(120), "options.save"])
        check(limitNow() == 120, "Save keeps it too")

        await visit(game, press: ["options.graphics.1", "options.cancel"])
        check(store.data(forKey: learned) != nil, "a layer tried and taken back: nothing forgotten")
        await visit(game, press: ["options.graphics.1"])
        check(GameOptionsStore.load(id).graphics != .automatic, "the layer stays")
        check(store.data(forKey: learned) == nil, "a layer picked by hand: self-healing starts over")
        store.set(Data("learned".utf8), forKey: learned)
        await visit(game, press: [limit(60)])
        check(store.data(forKey: learned) != nil, "the same layer as before: what was learned since stays")

        await visit(game, press: ["options.reset"])
        check(store.data(forKey: "options.\(id.key)") == nil, "back to Automatic leaves nothing behind")
        store.removeObject(forKey: learned)
    }
}

// Checks what happens as a game opens a page in the browser (GamePages), and draws the line that says so:
// tests/GamePagesTest/run.sh
import AppKit
import SwiftUI

@main
@MainActor
struct GamePagesTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    static func step(_ change: (inout GamePages.Look) -> Void = { _ in }) -> GamePages.Step {
        var look = GamePages.Look(curtainUp: false, sawPicture: true), pages = GamePages()
        change(&look)
        return pages.browserCame(look)
    }

    static func rules() {
        // God of War, 23.12.2026: its picture stood, the curtain had just sunk, nobody had touched anything.
        check(step() == .fetch, "a page of the game's own: the game comes back")
        check(step { $0.curtainUp = true; $0.sawPicture = false } == .later, "under the curtain: said once it has sunk")
        check(step { $0.sawPicture = false } == .leave, "no picture yet and no curtain: nothing to come back to")
        check(step { $0.playerActed = true } == .leave, "⌘-Tab or a click on the browser: the player's own choice")
        check(step { $0.left = true } == .leave, "the player had left the game: the browser is theirs")
        check(step { $0.handsOff = true } == .leave, "the overlay, or a window over the game: hands off")
        check(step { $0.ending = true } == .leave, "a game that ends opens its page over Nightforge, as it likes")
        check(step { $0.ending = true; $0.curtainUp = true } == .leave, "nor is it said under the curtain of its end")

        var pages = GamePages()
        let look = GamePages.Look(curtainUp: false, sawPicture: true)
        let steps = (0..<5).map { _ in pages.browserCame(look) }
        check(steps == [.fetch, .fetch, .fetch, .leave, .leave], "three times at most: \(steps)")
        check(GamePageNote.seconds > OverlayHold.seconds * 2, "time to read it and still hold the buttons")
    }

    static func line() {
        let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
        func draw(_ game: String, chord: String?, width: CGFloat? = nil, _ name: String) -> CGSize {
            let line = GamePageLine(game: game, chord: chord).frame(maxWidth: width).padding(24).background(Color(white: 0.35))
            let renderer = ImageRenderer(content: line)
            renderer.scale = 2
            guard let image = renderer.cgImage else { check(false, "\(name): no picture"); return .zero }
            if let folder {
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                    .write(to: folder.appendingPathComponent("\(name).png"))
            }
            return CGSize(width: image.width / 2, height: image.height / 2)
        }
        let pad = draw("God of War Ragnarök", chord: "L3 + R3", "seite-geoeffnet-pad")
        let mouse = draw("God of War Ragnarök", chord: nil, "seite-geoeffnet-maus")
        let long = draw("Warhammer 40,000: Space Marine 2 – Anniversary Collector's Edition", chord: "LS + RS", width: 620, "seite-geoeffnet-lang")
        check(pad.width > mouse.width, "without a pad no buttons are named: \(pad) \(mouse)")
        check(pad.height == mouse.height, "one line either way: \(pad) \(mouse)")
        check(long.width <= 620 + 48 && long.height == pad.height, "a long name is cut, never wrapped: \(long)")
    }

    /// The places that call it, by their text: none of them runs without a game.
    static func hooks() {
        func source(_ name: String) -> String { (try? String(contentsOfFile: "Sources/Nightforge/\(name).swift", encoding: .utf8)) ?? "" }
        let model = source("LibraryModel"), router = source("InputRouter")
        check(model.contains("case .raiseAgain where fetchingFromPage:"), "the curtain stays down while the game comes back")
        check(model.contains("PurchaseWatch.isBrowser(app), browserCame(app) { return }"), "nor does it come for a picture that went")
        check(router.contains("} else if GamePageNote.isShown {\n                model?.showGamePage()"), "L3 + R3 shows the page while the line stands")
        check(router.contains("GamePageNote.holdBegan()"), "and the line waits for the hold")
    }

    static func main() {
        rules()
        line()
        hooks()
        print(failures == 0 ? "✓ GamePagesTest" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

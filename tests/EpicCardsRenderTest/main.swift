// Draws the corner of Home with Epic's free-game cards (EpicFreeCard) off screen at 1440 × 900 and 1920 × 1080 in each text
// size, and checks what the layout rule promises: with the second card on, it is drawn above the foot, below the stage's
// covers, and the cards' height is within what EpicFreeLayout assumes; with it off, there is one card and the "Next:" line.
// The first card alone is drawn in the tight windows of a MacBook too: under the covers, clear of the arrow.
// tests/EpicCardsRenderTest/run.sh. The pictures: $NIGHTFORGE_RENDER_OUT (a folder outside the repository), if set.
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

@MainActor final class Measure: ObservableObject {
    var stack: CGRect = .zero
}

/// A flat colour as a cover: no picture from the net.
@MainActor func cover(_ color: NSColor) -> NSImage {
    let image = NSImage(size: NSSize(width: 240, height: 360))
    image.lockFocus()
    color.setFill()
    NSRect(x: 0, y: 0, width: 240, height: 360).fill()
    image.unlockFocus()
    return image
}

/// Around the moment of the run: with fixed days the series went red the minute Epic's week ended (24.12.2026, 17:00).
func day(_ days: Double) -> Date { Date().addingTimeInterval(days * 86_400) }

@MainActor func offers(title: String = "Skull and Bones Deluxe Edition", placeholder: Bool = false) -> EpicFreeGames.Deals {
    let page = URL(string: "https://store.epicgames.com/de/p/some-game")!
    let now = EpicFreeGames.Offer(id: "now", title: title, page: page, image: nil,
                                  start: day(-3), end: day(4))
    let next = EpicFreeGames.Offer(id: "next", title: "Another Rather Long Game Title", page: placeholder ? nil : page, image: nil,
                                   start: day(4), end: day(11))
    return EpicFreeGames.Deals(now: [now], next: [next])
}

struct Drawn {
    var stack: CGRect
    var controls: [String: CGRect]
}

/// The corner as Home sets it: bottom right, the gutter and 20 pt from the edges, over the night colour; the stage's
/// covers and title only as outlines.
@MainActor func draw(window: CGSize, scale: CGFloat, deals: EpicFreeGames.Deals, picture: String?, force: Bool? = nil) async -> Drawn {
    let measure = Measure()
    EpicFreeModel.shared.showForTest(deals, covers: ["now": cover(NSColor(red: 0.45, green: 0.2, blue: 0.2, alpha: 1)),
                                                     "next": cover(NSColor(red: 0.2, green: 0.3, blue: 0.45, alpha: 1))])
    let stageBottom = EpicFreeLayout.stageBottom(windowHeight: window.height)
    let root = ZStack(alignment: .topLeading) {
        Theme.night
        Rectangle().stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4])).frame(width: window.width * 0.64, height: stageBottom)
            .offset(x: window.width * 0.36)
        Rectangle().stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4])).frame(width: 320, height: 34)
            .offset(x: window.width * 0.64 - 160, y: stageBottom + 45)
        EpicFreeCard(window: window, forceSecond: force)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("root")) } action: { measure.stack = $0 }
            .padding(.trailing, Theme.gutter)
            .padding(.bottom, EpicFreeLayout.bottomMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
    .frame(width: window.width, height: window.height)
    .coordinateSpace(name: "root")
    .font(size: 13)
    .environment(\.textScale, scale)
    .environment(\.reduceMotion, true)
    .preferredColorScheme(.dark)

    let win = NSWindow(contentRect: NSRect(x: -6_000, y: -6_000, width: window.width, height: window.height),
                       styleMask: [.borderless], backing: .buffered, defer: false)
    win.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    win.contentView = host
    win.orderFrontRegardless()
    defer {
        PadFocus.shared.clear()
        win.orderOut(nil)
        win.contentView = nil
    }
    for _ in 0..<12 {
        try? await Task.sleep(for: .milliseconds(40))
        host.layoutSubtreeIfNeeded()
        win.displayIfNeeded()
    }
    if let picture, let path = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"], !path.isEmpty,
       let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(picture + ".png"))
    }
    var controls: [String: CGRect] = [:]
    for (id, frame) in PadFocus.shared.frames(in: win) {
        controls[id] = CGRect(x: frame.minX, y: window.height - frame.maxY, width: frame.width, height: frame.height)
    }
    return Drawn(stack: measure.stack, controls: controls)
}

@MainActor func run() async {
    let windows: [(name: String, size: CGSize)] = [("1440x900", CGSize(width: 1440, height: 900)), ("1920x1080", CGSize(width: 1920, height: 1080))]
    let scales: [(name: String, scale: CGFloat)] = [("1.00", 1), ("1.18", TextLevels.larger), ("1.35", TextLevels.tv), ("1.60", TextLevels.tvLarger)]
    for window in windows {
        for level in scales {
            let name = "\(window.name)-\(level.name)"
            let drawn = await draw(window: window.size, scale: level.scale, deals: offers(), picture: "epic-karten-\(name)")
            let two = EpicFreeLayout.showsSecond(window: window.size, textScale: level.scale)
            print("\(name): second card \(two ? "yes" : "no"), stack \(Int(drawn.stack.height)) high, top \(Int(drawn.stack.minY)), stage ends \(Int(EpicFreeLayout.stageBottom(windowHeight: window.size.height)))")
            check(drawn.controls[EpicFreeLayout.firstID] != nil, "\(name): the first card's button is reachable")
            check((drawn.controls[EpicFreeLayout.nextID] != nil) == two, "\(name): the second button is there exactly when the rule says so")
            if two, let first = drawn.controls[EpicFreeLayout.firstID], let next = drawn.controls[EpicFreeLayout.nextID] {
                check(first.minY < next.minY, "\(name): the first card above the second")
                check(drawn.stack.minY >= EpicFreeLayout.stageBottom(windowHeight: window.size.height), "\(name): the cards stay under the covers: \(drawn.stack.minY)")
            }
            // The rule's heights hold the drawing, at every text size, with both cards.
            // Both cards forced, in the window itself: where the rule says no, the picture shows why (the stage's outline).
            if !two { _ = await draw(window: window.size, scale: level.scale, deals: offers(), picture: "epic-karten-\(name)-beide-erzwungen", force: true) }
            let both = await draw(window: CGSize(width: window.size.width, height: 2400), scale: level.scale, deals: offers(), picture: nil)
            let assumed = EpicFreeLayout.stackHeight(textScale: level.scale)
            print("  both cards at \(level.name): \(Int(both.stack.height)) high, rule assumes \(Int(assumed))")
            check(both.stack.height <= assumed + 1, "\(name): the cards are not taller than the rule assumes: \(both.stack.height) > \(assumed)")
            check(both.stack.width <= EpicFreeLayout.width + 1, "\(name): the cards keep their width")
        }
    }
    // The first card alone, where the room is tight: Home in an ordinary window and in full screen on a 14-inch MacBook, and in
    // full screen on a 13-inch one (Home's own size, without the bars above and below it).
    let tight: [(name: String, size: CGSize)] = [("1512x707", CGSize(width: 1512, height: 707)), ("1512x830", CGSize(width: 1512, height: 830)),
                                                 ("1440x748", CGSize(width: 1440, height: 748)), ("1920x928", CGSize(width: 1920, height: 928))]
    for window in tight {
        for level in scales {
            let name = "\(window.name)-\(level.name)"
            let shows = EpicFreeLayout.showsFirst(window: window.size, textScale: level.scale)
            let one = await draw(window: window.size, scale: level.scale, deals: offers(title: "Marvel's Guardians of the Galaxy: Deluxe Edition"),
                                 picture: "epic-karte-\(name)", force: false)
            let assumed = EpicFreeLayout.firstHeight(textScale: level.scale, width: EpicFreeLayout.firstWidth(window: window.size))
            print("\(name): first card \(shows ? "yes" : "no"), \(Int(one.stack.width)) wide, \(Int(one.stack.height)) high, rule assumes \(Int(assumed))")
            check(one.stack.height <= assumed + 1, "\(name): the first card is not taller than the rule assumes: \(one.stack.height) > \(assumed)")
            guard shows else { continue }
            let bottom = EpicFreeLayout.stageBottom(windowHeight: window.size.height)
            let title = CGRect(x: window.size.width * 0.64 - 160, y: bottom + 45, width: 320, height: 34)
            check(one.stack.minY >= bottom, "\(name): the first card stays under the covers: \(one.stack.minY) < \(bottom)")
            check(!one.stack.intersects(title), "\(name): the first card stays clear of the arrow: \(one.stack) and \(title)")
        }
    }
    // A placeholder as the next offer: never a card of its own, the line stays.
    let surprise = await draw(window: CGSize(width: 1920, height: 2400), scale: 1, deals: offers(placeholder: true), picture: nil)
    check(surprise.controls[EpicFreeLayout.nextID] == nil && surprise.controls[EpicFreeLayout.firstID] != nil, "a placeholder gets no card")
}

@main struct Main {
    static func main() async {
        await MainActor.run { Theme.margins = TVRules.normal }
        await run()
        await MainActor.run {
            if failures == 0 { print("✓ Epic cards: both fit where the rule shows them") } else { print("✗ \(failures) failures") }
            exit(failures == 0 ? 0 : 1)
        }
    }
}

// The picture behind console mode's pages (ConsoleBackdrop) goes over from one game to the next: the old one stays whole
// while the new one fades in over it, so nothing on the way is darker than the darker of the two. A game without a picture
// fades to the night, and two pictures at most lie over it. Drawn in a window that never shows, its brightness looked at
// every few milliseconds.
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

final class Pick: ObservableObject {
    @Published var game: Game?
    @Published var place = ConsoleArt.Place.home
}

/// The picture alone, with the game and page `pick` names.
struct Behind: View {
    @ObservedObject var pick: Pick
    let metrics: ConsoleMetrics
    var body: some View { ConsoleBackdrop(game: pick.game, place: pick.place, metrics: metrics) }
}

/// What was seen from the choice until the screen stood still: how bright, and how many pictures lay over the night.
struct Way {
    var brightness: [Double] = []
    var pictures: [Int] = []
    var from: Double { brightness.first ?? 0 }
    var to: Double { brightness.last ?? 0 }
    var darkest: Double { brightness.min() ?? 0 }
    var brightest: Double { brightness.max() ?? 0 }
}

@MainActor final class Screen {
    let pick = Pick()
    private let size = CGSize(width: 960, height: 540)
    private let window: NSWindow
    private let host: NSView

    init() {
        let host = NSHostingView(rootView: Behind(pick: pick, metrics: ConsoleMetrics(size: size)).frame(width: size.width, height: size.height))
        host.sizingOptions = []
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.host = host
        host.layoutSubtreeIfNeeded()
    }

    func brightness() -> Double {
        let (width, height) = (96, 54)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        guard let data = rep.bitmapData else { return -1 }
        var total = 0.0
        for y in 0..<height {
            for x in 0..<width {
                let pixel = data + y * rep.bytesPerRow + x * 4
                total += 0.2126 * Double(pixel[0]) + 0.7152 * Double(pixel[1]) + 0.0722 * Double(pixel[2])
            }
        }
        return total / Double(width * height)
    }

    /// The layers holding a picture; 0 when SwiftUI keeps them some other way.
    private func pictures(_ layer: CALayer?) -> Int {
        guard let layer else { return 0 }
        let own = layer.contents.map { CFGetTypeID($0 as CFTypeRef) == CGImage.typeID } == true ? 1 : 0
        return own + (layer.sublayers ?? []).reduce(0) { $0 + pictures($1) }
    }

    /// Chooses `game` – and `later`, that many milliseconds on – and watches until the last choice's picture stands: the
    /// curtain's scene names `scene` with a new picture (nil: a game without one), and nothing has changed for a while
    /// since then.
    func choose(_ game: Game?, scene: String?, later: (after: Int, game: Game)? = nil) async -> Way {
        var way = Way(brightness: [brightness()], pictures: [pictures(host.layer)])
        let before = GameBackdrop.pageScene?.picture
        pick.game = game
        var waiting = later
        let start = Date()
        var (still, last, arrived) = (Date(), way.from, false)
        while -start.timeIntervalSinceNow < 15 {
            try? await Task.sleep(for: .milliseconds(8))
            if let next = waiting, -start.timeIntervalSinceNow * 1000 >= Double(next.after) {
                pick.game = next.game
                (waiting, still) = (nil, Date())
            }
            let value = brightness()
            way.brightness.append(value)
            way.pictures.append(pictures(host.layer))
            if abs(value - last) > 0.3 { (still, last) = (Date(), value) }
            guard waiting == nil, GameBackdrop.pageScene?.game == scene, scene == nil || GameBackdrop.pageScene?.picture !== before else { continue }
            if !arrived { (arrived, still) = (true, Date()) }
            if -still.timeIntervalSinceNow > 0.7 { break }
        }
        return way
    }
}

/// A picture of one grey, as the game's wide art.
@MainActor func art(_ appID: Int, _ grey: CGFloat) {
    let context = CGContext(data: nil, width: 1920, height: 620, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [grey, grey, grey, 1])!)
    context.fill(CGRect(x: 0, y: 0, width: 1920, height: 620))
    let data = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try? FileManager.default.createDirectory(at: ArtworkStore.cacheDirectory, withIntermediateDirectories: true)
    try? data.write(to: ArtworkStore.cacheDirectory.appendingPathComponent("steam.\(appID)_hero"))
}

@MainActor func game(_ appID: Int, _ name: String) -> Game {
    Game(gameID: .steam(appID), name: name, bottle: Bottle(name: "Nightforge", url: ModelWorld.home), steamRoot: ModelWorld.home,
         steamExeWindowsPath: "C:\\steam.exe", installDir: ModelWorld.home, sizeOnDisk: 1)
}

/// Whether it was seen on its way, at some brightness between its ends.
func faded(_ way: Way) -> Bool {
    way.brightness.contains { $0 > min(way.from, way.to) + 0.6 && $0 < max(way.from, way.to) - 0.6 }
}

/// Nothing on the way darker than the darker end, nor brighter than the brighter one; `darkest` and `brightest` name them
/// when more than two games are in it.
@MainActor func steady(_ way: Way, _ what: String, darkest: Double? = nil, brightest: Double? = nil) {
    let low = darkest ?? min(way.from, way.to), high = brightest ?? max(way.from, way.to)
    check(way.darkest >= low - 1.5, "\(what): darker on the way than either end: \(Int(way.from)) → \(Int(way.darkest)) → \(Int(way.to))")
    check(way.brightest <= high + 1.5, "\(what): brighter on the way than either end: \(Int(way.from)) → \(Int(way.brightest)) → \(Int(way.to))")
    check(way.pictures.allSatisfy { $0 <= 2 }, "\(what): more than two pictures: \(way.pictures.max() ?? 0)")
}

@main
struct ConsoleBackdropTest {
    @MainActor static func main() async {
        ModelWorld.begin()
        let (bright, dim, middle, bare) = (game(1001, "Bright"), game(1002, "Dim"), game(1003, "Middle"), game(1004, "Bare"))
        art(1001, 0.9)
        art(1002, 0.35)
        art(1003, 0.65)

        var fades: [(String, Bool)] = []  // each transition that should be seen on its way, and whether it was
        for place in [ConsoleArt.Place.home, .library] {
            let screen = Screen()
            screen.pick.place = place
            let night = screen.brightness()
            let first = await screen.choose(bright, scene: "Bright")
            check(first.to > night + 8, "\(place): the picture shows over the night: \(night) → \(first.to)")

            let down = await screen.choose(dim, scene: "Dim")
            steady(down, "\(place), a dimmer picture")
            check(down.from - down.to > 3, "\(place): the two pictures can be told apart: \(down.from) → \(down.to)")
            let up = await screen.choose(middle, scene: "Middle")
            steady(up, "\(place), a brighter picture")
            fades += [("\(place), a dimmer picture", faded(down)), ("\(place), a brighter picture", faded(up))]

            // One chosen while the last still fades in waits for it: no more than two, and nothing goes dark. Several rounds,
            // as what comes first varies, the next picture or the end of the running fade. Middle stands, then Bright, and
            // Dim while Bright still comes in.
            for round in 1...4 {
                let quick = await screen.choose(bright, scene: "Dim", later: (after: 280, game: dim))
                steady(quick, "\(place), quickly on \(round)", darkest: down.to, brightest: first.to)
                check(abs(quick.to - down.to) < 2, "\(place), quickly on \(round): the last chosen stands: \(quick.to) for \(down.to)")
                _ = await screen.choose(middle, scene: "Middle")
            }

            let none = await screen.choose(bare, scene: nil)
            steady(none, "\(place), to a game without a picture", darkest: night)
            check(abs(none.to - night) < 2, "\(place): a game without a picture stands before the plain night: \(none.to)")
            fades.append(("\(place), to a game without a picture", faded(none)))

            let back = await screen.choose(middle, scene: "Middle")
            steady(back, "\(place), from the night")
            check(abs(back.to - up.to) < 2, "\(place): the picture comes back: \(back.to) for \(up.to)")
            if let most = back.pictures.max(), most > 0 {
                check(back.pictures.last == 1, "\(place): after the fade only one picture is left: \(back.pictures.last ?? 0)")
            }
        }

        // From Home to the library and back, the same game: one picture into the other.
        let screen = Screen()
        _ = await screen.choose(bright, scene: "Bright")
        let home = screen.brightness()
        screen.pick.place = .library
        let into = await screen.choose(bright, scene: "Bright")
        steady(into, "Home to the library")
        check(into.to < home - 3, "the library's picture lies darker than Home's: \(home) → \(into.to)")

        // A Mac that draws no fade at all (display asleep) says so; one that does must show them all.
        if fades.contains(where: \.1) {
            for (what, seen) in fades where !seen { check(false, "\(what): no fade seen, a jump from one end to the other") }
        } else {
            print("– the fades themselves were not seen, only their ends: skipped")
        }
        guard failures == 0 else {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ The picture behind console mode's pages goes over without going dark")
    }
}

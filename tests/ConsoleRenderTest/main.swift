// Draws console mode's pages and its opening and checks them: tests/ConsoleRenderTest/run.sh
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

func pause(_ milliseconds: Int) async { try? await Task.sleep(for: .milliseconds(milliseconds)) }

/// The page as pixels, one per point.
struct Pixels {
    let width: Int, height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) {
        (width, height) = (image.width, image.height)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        bytes.withUnsafeMutableBytes { out in
            let context = CGContext(data: out.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        self.bytes = bytes
    }

    func colour(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
        let i = (y * width + x) * 4
        return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]))
    }

    /// Where pixels that `match` lie within `area`.
    func bounds(in area: CGRect, _ match: ((r: Int, g: Int, b: Int)) -> Bool) -> CGRect? {
        var (left, top, right, bottom) = (Int.max, Int.max, -1, -1)
        for y in max(0, Int(area.minY))..<min(height, Int(area.maxY)) {
            for x in max(0, Int(area.minX))..<min(width, Int(area.maxX)) where match(colour(x, y)) {
                left = min(left, x); right = max(right, x); top = min(top, y); bottom = max(bottom, y)
            }
        }
        return right < 0 ? nil : CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
    }
}

@MainActor func write(_ image: CGImage, _ name: String) {
    guard let folder = ProcessInfo.processInfo.environment["NIGHTFORGE_RENDER_OUT"] else { return }
    try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
        .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
}

func canvas(_ size: CGSize) -> CGContext {
    CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// The library view in a window that never shows.
@MainActor final class Page {
    let size: CGSize
    private let window: NSWindow
    private let host: NSView

    init(_ model: LibraryModel, size: CGSize, scale: CGFloat) {
        self.size = size
        let root = LibraryView().environmentObject(model).frame(width: size.width, height: size.height)
            .environment(\.textScale, scale).environment(\.reduceMotion, true).preferredColorScheme(.dark)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.host = host
    }

    func picture(_ name: String) async -> Pixels {
        host.layoutSubtreeIfNeeded()
        await pause(700)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        write(rep.cgImage!, name)
        return Pixels(rep.cgImage!)
    }

    /// The colour at a place once it is as it should be: a picture fades in half a second, on a busy Mac in several.
    func colour(_ x: Int, _ y: Int, in name: String, until settled: ((r: Int, g: Int, b: Int)) -> Bool) async -> (r: Int, g: Int, b: Int) {
        var colour = await picture(name).colour(x, y)
        for _ in 0..<10 where !settled(colour) { colour = await picture(name).colour(x, y) }
        return colour
    }

    /// Up on the pad's cross, with nothing highlighted: where the highlight goes.
    func up() -> String? {
        PadFocus.shared.clear()
        PadFocus.shared.move(dx: 0, dy: -1, in: window)
        return PadFocus.shared.focused
    }

    func close() { window.contentView = nil }
}

/// The orange frame around what is chosen.
func isFrame(_ c: (r: Int, g: Int, b: Int)) -> Bool { c.r > 225 && (140...195).contains(c.g) && (35...110).contains(c.b) }
/// The N's metal, down to its darkest corner (the light of its seam is blue, with little red in it).
func isMetal(_ c: (r: Int, g: Int, b: Int)) -> Bool { c.r > 72 && c.g > 72 && c.b > 72 }

/// The games the library shows, in its order.
@MainActor func shown(_ model: LibraryModel) -> [Int] { model.librarySections.flatMap(\.items) }

@MainActor func pages() async {
    for number in 1...17 {
        ModelWorld.steamGame(1000 + number, "Game \(number)", lastPlayed: 1_700_000_000 - number)
    }
    ModelWorld.steamGame(1100, "Waiting", flags: 1026, toDownload: 1_000_000)
    let screens: [(name: String, size: CGSize, scale: CGFloat, tv: Bool)] = [
        ("tv", CGSize(width: 1920, height: 1080), TextLevels.tv, true),
        ("tv-gross", CGSize(width: 1920, height: 1080), TextLevels.tvLarger, true),
        ("macbook", CGSize(width: 1512, height: 982), TextLevels.normal, false),
    ]
    for screen in screens {
        UserDefaults.standard.set(true, forKey: ConsoleMode.onKey)
        let model = LibraryModel()
        await ModelWorld.scan(model)
        model.controllerConnected = true
        check(model.consoleSurface, "\(screen.name): console mode has its own pages")
        let page = Page(model, size: screen.size, scale: screen.scale)
        let m = ConsoleMetrics(size: screen.size, larger: screen.scale == TextLevels.tvLarger)

        // Home: the chosen cover framed at the margin, the header's N where the opening's lands.
        var pixels = await page.picture("konsole-start-\(screen.name)")
        // A screen taller than 16:9 has the page a little lower; the button above glows in the frame's colour.
        let slack = max(0, screen.size.height - m.header - m(970)) / 2
        let row = CGRect(x: 0, y: m(640) + slack, width: screen.size.width, height: m(340))
        let frame = pixels.bounds(in: row, isFrame)
        check(frame != nil, "\(screen.name): the chosen cover has its frame")
        if let frame {
            check(abs(frame.minX - m(92)) <= 3, "\(screen.name): it stands at the margin: \(frame.minX) for \(m(92))")
            check(frame.maxX <= m(100 + 196 + 14), "\(screen.name): one frame, around one cover: \(frame)")
            check(frame.maxY <= screen.size.height - m(90), "\(screen.name): it ends above the hints: \(frame.maxY)")
        }
        let mark = pixels.bounds(in: m.mark.insetBy(dx: -m(12), dy: -m(12)), isMetal)
        let opening = ConsoleOpeningLayers(metrics: m)
        opening.frame = CGRect(origin: .zero, size: screen.size)
        opening.layout()
        opening.stand(seam: 0, metal: 1, night: 0, journey: 1)
        CATransaction.flush()
        let context = canvas(screen.size)
        context.setFillColor(CGColor(red: 0.06, green: 0.08, blue: 0.11, alpha: 1))
        context.fill(CGRect(origin: .zero, size: screen.size))
        opening.layer?.render(in: context)
        let landed = context.makeImage()!
        write(landed, "konsole-ankunft-\(screen.name)")
        let arrival = Pixels(landed).bounds(in: CGRect(origin: .zero, size: screen.size), isMetal)
        check(mark != nil && arrival != nil, "\(screen.name): the header's N and the opening's are there")
        if let mark, let arrival {
            check(abs(mark.minX - arrival.minX) <= 2 && abs(mark.minY - arrival.minY) <= 2 && abs(mark.maxX - arrival.maxX) <= 2 && abs(mark.maxY - arrival.maxY) <= 3,
                  "\(screen.name): the opening's N lands on the header's: \(arrival) on \(mark)")
        }

        // The last tile: the whole library.
        model.selectOnHome(place: model.homeRail.count)
        pixels = await page.picture("konsole-alle-\(screen.name)")
        check(pixels.bounds(in: row, isFrame).map { abs($0.minX - m(92)) <= 3 } == true, "\(screen.name): the library's tile comes to the margin as well")

        // The library: seven covers, the frame moves along, nothing past the margin.
        model.goLibrary()
        check(shown(model).count > ConsoleSurface.columns, "\(screen.name): there are games")
        let first = await page.picture("konsole-bibliothek-\(screen.name)")
        let list = CGRect(x: 0, y: m(215), width: screen.size.width, height: m(380))
        check(first.bounds(in: list, isFrame) != nil, "\(screen.name): the chosen game has its frame in the library")
        check(model.gridLayout.rows.first?.count == ConsoleSurface.columns, "\(screen.name): the pad goes through rows of seven: \(model.gridLayout.rows.first?.count ?? 0)")
        model.selectedIndex = shown(model)[ConsoleSurface.columns - 1]
        let last = await page.picture("konsole-bibliothek-rechts-\(screen.name)")
        let right = last.bounds(in: list, isFrame)
        check(right.map { $0.maxX <= screen.size.width - m(84) && $0.minX > screen.size.width - m(330) } == true,
              "\(screen.name): the seventh cover ends at the right margin: \(String(describing: right))")

        // The game's own page: the same button at the same place as on Home, and what the page says besides peeks in.
        model.selectedIndex = shown(model)[0]
        model.openDetail()
        pixels = await page.picture("konsole-spiel-\(screen.name)")
        let button = pixels.bounds(in: CGRect(x: 0, y: m(480) + slack, width: m(420), height: m(150)), isFrame)
        check(button.map { abs($0.minX - m.side) <= m(16) && $0.maxY <= m(110 + 484 + 14) + slack } == true,
              "\(screen.name): Play stands on the game's page where it stood on Home: \(String(describing: button))")

        // Back from a session: the line at the bottom (AfterPlay), on this page.
        let line = AfterPlay.line(minutes: 57, save: .synced)
        Toasts.shared.show(line.played, note: line.save, stays: true)
        _ = await page.picture("konsole-spiel-zeile-\(screen.name)")
        Toasts.shared.dismiss()
        page.close()
    }
}

@MainActor func shelves() async {
    ModelWorld.gogLibrary([(id: "1207658924", title: "Not Here")])  // in the account, not on this Mac
    UserDefaults.standard.set(true, forKey: ConsoleMode.onKey)
    let model = LibraryModel()
    await ModelWorld.scan(model)
    let everything = shown(model).count
    check(model.consoleShelf == .all && !model.filters.narrows, "before the library opens no shelf is set")
    model.goLibrary()
    check(model.consoleShelf == .installed, "the library opens on what can be played now")
    check(shown(model).count < everything, "a game that isn't downloaded isn't on that shelf")
    check(model.consoleShelves == [.installed, .all], "no “play later” while nothing is marked")
    check(!model.stepShelf(-1), "L2 at the first shelf does nothing")
    check(model.stepShelf(1) && model.consoleShelf == .all && shown(model).count == everything, "R2: every game")
    check(!model.stepShelf(1), "R2 at the last shelf does nothing")
    if let game = model.allGames.first {
        model.toggleLater(game)
        check(model.stepShelf(1) && model.consoleShelf == .later && shown(model).count == 1, "a marked game: the third shelf with it alone")
    }
    // What narrows a shelf besides its name shows, and the number is that of the covers.
    model.showShelf(.installed)
    check(!model.filters.narrowsShelf, "a shelf alone is no filter to point at")
    model.filters.toggle(.couch)
    check(model.filters.narrowsShelf && model.consoleShelf == .installed, "a switch in the filter panel leaves the shelf and is pointed at")
    check(model.shelfCount(model.filters) == shown(model).count && shown(model).count < everything - 1,
          "the shelf's number is that of its covers: \(model.shelfCount(model.filters)) for \(shown(model).count)")
    model.filters.toggle(.couch)
    // A store that has nothing on this shelf: all of its games, with the shelf that shows them chosen.
    model.filters.store = .gog
    check(model.consoleShelf == .all && model.filters.store == .gog && shown(model).count == 1, "an emptied shelf gives way to all games")
    check(model.consoleShelves.contains(model.consoleShelf), "the shelf the library stands on is one of those it names")
    model.filters.store = nil
    model.showShelf(.installed)
    model.searchText = "game 1"
    check(!model.stepShelf(1), "while a search shows, L2 and R2 leave the shelf alone")
    model.searchText = ""
    model.unshelve()
    check(!model.filters.narrows, "back at the desk no filter stays that the player didn't set")

    // The player's own filter counts, not the shelf.
    model.filters = LibraryFilters(on: [.onMac])
    model.shelveForConsole()
    model.unshelve()
    check(model.filters.has(.onMac), "a filter the player set stays when console mode goes")

    UserDefaults.standard.set(false, forKey: ConsoleMode.onKey)
    let desk = LibraryModel()
    await ModelWorld.scan(desk)
    desk.gridColumns = 5
    desk.goLibrary()
    check(desk.gridLayout.rows.first?.count == 5, "at the desk the grid's own columns count")
    check(!desk.consoleSurface && !desk.filters.narrows && shown(desk).count == everything, "at the desk the library opens as before: every game")
}

/// The library opens at the chosen game, also far down and the first time; behind a game without a picture is the night.
@MainActor func opens() async {
    UserDefaults.standard.set(true, forKey: ConsoleMode.onKey)
    let model = LibraryModel()
    await ModelWorld.scan(model)
    model.controllerConnected = true
    let page = Page(model, size: CGSize(width: 1920, height: 1080), scale: TextLevels.tv)

    model.selectOnHome(place: 0)
    guard let first = model.selected else { return check(false, "Home has a first game") }
    let white = canvas(CGSize(width: 1920, height: 620))
    white.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    white.fill(CGRect(x: 0, y: 0, width: 1920, height: 620))
    try? NSBitmapImageRep(cgImage: white.makeImage()!).representation(using: .jpeg, properties: [:])?
        .write(to: ArtworkStore.cacheDirectory.appendingPathComponent("\(first.gameID.key)_hero"))
    var bare: Int?
    for place in 1..<model.homeRail.count where bare == nil {
        if await ArtworkStore.shared.stageBackdrop(for: model.games[model.homeRail[place]]) == nil { bare = place }
    }
    let bright = await page.colour(1800, 200, in: "konsole-start-mit-bild") { $0.r > 120 }
    check(bright.r > 120, "a game's picture stands behind Home: \(bright)")
    if let bare {
        model.selectOnHome(place: bare)
        let dark = await page.colour(1800, 200, in: "konsole-start-ohne-bild") { $0.r < 40 }
        check(dark.r < 40, "a game without one doesn't stand before the last game's: \(dark)")
    } else {
        check(false, "a game without a picture is on Home")
    }

    model.selectOnHome(place: 0)
    guard let far = model.games.firstIndex(where: { $0.name == "Game 17" }) else { return check(false, "Game 17 is there") }
    model.selectedIndex = far
    model.goLibrary()
    check(model.selected?.name == "Game 17", "the chosen game stays when the library opens: \(model.selected?.name ?? "none")")
    let library = await page.picture("konsole-bibliothek-unten")
    let frame = library.bounds(in: CGRect(x: 0, y: 215, width: 1920, height: 1080 - 215), isFrame)
    check(frame.map { $0.height > 300 && $0.maxY <= 1080 - 90 } == true, "the library opens at the chosen game, whole and over the hints: \(String(describing: frame))")
    for shelf in model.consoleShelves {
        model.showShelf(shelf)
        _ = await page.picture("konsole-regal-\(shelf)")
        let place = page.up()
        check(place == "console.shelf.\(shelf)", "up from the covers of \(shelf) comes to that shelf's name: \(place ?? "nothing")")
    }
    PadFocus.shared.clear()

    // R3 held in the library by name: the letters at the right edge, in the couch's size.
    model.filters.sort = .name
    check(model.offersLetterJump, "by name the letters are there")
    LetterJump.shared.press(ObjectIdentifier(model))
    let letters = await page.picture("konsole-buchstaben")
    LetterJump.shared.cancel()
    let mark = letters.bounds(in: CGRect(x: 1840, y: 100, width: 80, height: 880), isFrame)
    check(mark.map { $0.height >= 20 && $0.width >= 24 } == true, "the letter it stands on can be read from the couch: \(String(describing: mark))")
    page.close()
}

/// The last game on this Mac goes while the library stands on "Installed". Runs last: it empties the made-up Mac.
@MainActor func emptied() async {
    UserDefaults.standard.set(true, forKey: ConsoleMode.onKey)
    let model = LibraryModel()
    await ModelWorld.scan(model)
    model.goLibrary()
    check(model.consoleShelf == .installed, "on what can be played")
    for number in 1...17 { ModelWorld.removeSteamGame(1000 + number, "Game \(number)") }
    ModelWorld.removeSteamGame(1100, "Waiting")
    await ModelWorld.scan(model)
    check(model.consoleShelves == [.all] && model.consoleShelf == .all, "nothing installed any more: every game, no empty shelf: \(model.consoleShelf)")
    check(shown(model).count == 1, "the game in the account shows: \(shown(model).count)")
}

@MainActor func art() {
    // A picture of one grey: how bright it is, and that a bright one gets more of the night.
    func grey(_ value: CGFloat) -> CGImage {
        let context = canvas(CGSize(width: 64, height: 36))
        context.setFillColor(CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [value, value, value, 1])!)
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 36))
        return context.makeImage()!
    }
    for value in [0.1, 0.5, 0.95] as [CGFloat] {
        check(abs(ConsoleArt.brightness(of: grey(value)) - value) < 0.02, "a picture of \(value) is \(ConsoleArt.brightness(of: grey(value))) bright")
        guard let behind = ConsoleArt.whole(grey(value), aspect: 16 / 9, width: 320, place: .library) else { check(false, "a picture behind the library"); continue }
        let top = Pixels(behind).colour(160, 4)
        check(top.r < 80, "the library's words stay readable over a picture of \(value): \(top.r) at the top")
        let foot = Pixels(behind).colour(160, behind.height - 3)
        check(foot.r < 28, "its foot is night: \(foot.r)")
    }
    if let home = ConsoleArt.home(grey(0.9), aspect: 16 / 9, width: 640) {
        let pixels = Pixels(home)
        check(pixels.colour(100, 150).r < 20, "Home: the game's name stands on the night")
        check(pixels.colour(560, 120).r > 150, "Home: the picture shows clear on the right")
        check(pixels.colour(560, home.height - 4).r < 24, "Home: the covers' row stands on the night")
    } else { check(false, "a picture behind Home") }
}

/// The rest picture: when it comes, and that the time never stands where it stood.
@MainActor func rest() async {
    let plan = ConsoleRestPlan.self
    check(!plan.rests(idle: 299, free: 9000) && plan.rests(idle: 300, free: 300), "after five minutes without a touch")
    check(!plan.rests(idle: 3600, free: 2), "not right after an hour's game whose pad macOS didn't count")
    let places = (0..<60).map(plan.place)
    check(places.allSatisfy { (0..<1).contains($0.x) && (0..<1).contains($0.y) }, "always on the screen")
    for (one, next) in zip(places, places.dropFirst()) {
        check(abs(one.x - next.x) > 0.3, "it moves well away: \(one) → \(next)")
    }
    for quarter in 0..<4 {
        let (x, y) = (Double(quarter % 2) / 2, Double(quarter / 2) / 2)
        check(places.filter { ($0.x >= x && $0.x < x + 0.5) && ($0.y >= y && $0.y < y + 0.5) }.count >= 9, "no corner is left out (\(quarter))")
    }
    let rest = ConsoleRest.shared
    rest.look(free: true, idle: 9000)
    check(!rest.on && !rest.takesPresses, "the page only just got free: not yet")
    let size = CGSize(width: 1920, height: 1080)
    let host = NSHostingView(rootView: ConsoleRestFace(step: 1, metrics: ConsoleMetrics(size: size)).frame(width: size.width, height: size.height))
    host.sizingOptions = []
    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    await pause(300)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1920, pixelsHigh: 1080, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    host.cacheDisplay(in: host.bounds, to: rep)
    write(rep.cgImage!, "ruhebild")
    let pixels = Pixels(rep.cgImage!)
    check(pixels.colour(960, 1070) == (0, 0, 0) && pixels.colour(1900, 20) == (0, 0, 0), "black everywhere else, so an OLED's pixels rest")
    let face = pixels.bounds(in: CGRect(origin: .zero, size: size)) { $0.r > 60 }
    check(face.map { $0.width < 460 && $0.height < 300 && $0.minX > 60 && $0.maxX < 1860 } == true, "the N and the time, together and whole: \(String(describing: face))")
    window.contentView = nil
}

/// The curtain over console mode's picture: it stays, and the N and the name stand on enough night.
@MainActor func curtain() async {
    let size = CGSize(width: 1920, height: 1080)
    let context = canvas(size)
    for (x, value) in [(0, 0.9), (640, 0.5), (1280, 0.9)] as [(CGFloat, CGFloat)] {
        context.setFillColor(CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [value, value * 0.7, value * 0.4, 1])!)
        context.fill(CGRect(x: x, y: 0, width: 640, height: 1080))
    }
    guard let picture = ConsoleArt.home(context.makeImage()!, aspect: 16 / 9) else { return check(false, "a picture behind Home") }
    let state = GameBackdrop.State()
    (state.game, state.stage) = ("A Game With A Long Name", .behind)
    var pictures: [Pixels] = []
    for (name, scene) in [("vorhang-konsole", GameBackdrop.Scene(game: state.game, picture: picture)), ("vorhang", nil)] {
        state.scene = scene
        let host = NSHostingView(rootView: BackdropView(state: state).environment(\.reduceMotion, true).environment(\.textScale, TextLevels.tv)
            .frame(width: size.width, height: size.height).preferredColorScheme(.dark))
        host.sizingOptions = []
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -9000, y: -9000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        await pause(400)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1920, pixelsHigh: 1080, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        write(rep.cgImage!, name)
        pictures.append(Pixels(rep.cgImage!))
        window.contentView = nil
    }
    let (over, plain) = (pictures[0], pictures[1])
    check(over.colour(1800, 200).r > 90, "the game's picture stays in sight on the curtain: \(over.colour(1800, 200))")
    check(over.colour(1300, 420).r < 75, "around the N there is night over it: \(over.colour(1300, 420))")
    check(plain.colour(1800, 200).r < 40, "at the desk the curtain is the plain night: \(plain.colour(1800, 200))")
}

@main
struct ConsoleRenderTest {
    @MainActor static func main() async {
        ModelWorld.begin()
        art()
        await pages()
        await shelves()
        await opens()
        await curtain()
        await rest()
        await emptied()
        guard failures == 0 else {
            print("\(failures) check(s) failed")
            exit(1)
        }
        print("✓ console mode drawn: home, library and opening on a TV, with larger text and on a MacBook")
        exit(0)
    }
}

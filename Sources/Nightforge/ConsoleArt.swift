import AppKit
import SwiftUI

/// The pictures behind console mode's pages, each made once per game and screen shape: the game's art with its fades into
/// the night drawn in. Over the window it is then a single picture – no live blur, mask or gradient behind the covers that
/// move over it.
enum ConsoleArt {
    enum Place: String { case home, library }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static func night(_ alpha: CGFloat) -> CGColor {
        CGColor(colorSpace: space, components: [0x0F / 255, 0x14 / 255, 0x1C / 255, alpha])!
    }

    /// Home: the art fills the right side of the screen, softly into the night on its left and at its foot, where the name,
    /// the button and the covers stand. `focus`: which part of a wide picture shows, 0 its left end, 1 its right.
    static func home(_ art: CGImage, aspect: CGFloat, width: CGFloat = 1920, focus: CGFloat = 0.62) -> CGImage? {
        draw(aspect: aspect, width: width) { context, size in
            let place = CGRect(x: size.width * 760 / 1920, y: 0, width: size.width * 1160 / 1920, height: size.height)
            let scale = max(place.width / CGFloat(art.width), place.height / CGFloat(art.height))
            let drawn = CGSize(width: CGFloat(art.width) * scale, height: CGFloat(art.height) * scale)
            context.saveGState()
            context.clip(to: place)
            context.draw(art, in: CGRect(x: place.minX + (place.width - drawn.width) * focus, y: (size.height - drawn.height) / 2,
                                         width: drawn.width, height: drawn.height))
            fade(context, from: CGPoint(x: place.minX, y: 0), to: CGPoint(x: place.maxX, y: 0),
                 [(0, 1), (0.12, 0.94), (0.26, 0.68), (0.42, 0.28), (0.6, 0)])
            context.restoreGState()
            fade(context, from: CGPoint(x: 0, y: size.height), to: .zero, [(0, 0.45), (0.18, 0.05), (0.46, 0), (0.76, 0.9), (1, 1)])
        }
    }

    /// A soft picture over the whole screen: behind the library, and on Home for a game without wide art. `soft` is already
    /// blurred (ArtworkStore.stageBackdrop).
    static func whole(_ soft: CGImage, aspect: CGFloat, width: CGFloat = 960, place: Place) -> CGImage? {
        draw(aspect: aspect, width: width) { context, size in
            let scale = max(size.width / CGFloat(soft.width), size.height / CGFloat(soft.height)) * 1.08
            let drawn = CGSize(width: CGFloat(soft.width) * scale, height: CGFloat(soft.height) * scale)
            context.draw(soft, in: CGRect(x: (size.width - drawn.width) * 0.6, y: (size.height - drawn.height) / 2,
                                          width: drawn.width, height: drawn.height))
            fade(context, from: CGPoint(x: 0, y: size.height), to: .zero,
                 place == .library ? [(0, veil(over: brightness(of: soft))), (0.7, 0.9), (1, 0.96)] : [(0, 0.5), (0.46, 0.35), (0.78, 0.9), (1, 1)])
            if place == .home {
                fade(context, from: .zero, to: CGPoint(x: size.width, y: 0), [(0, 0.7), (0.42, 0.45), (0.7, 0.1), (1, 0.1)])
            }
        }
    }

    /// How much night lies over the library's top, where the names stand: a bright picture gets more of it, so they read
    /// the same over snow as over a cave.
    static func veil(over brightness: CGFloat) -> CGFloat { min(0.55 + max(brightness - 0.2, 0) * 0.7, 0.84) }

    /// The picture's middle brightness, 0…1.
    static func brightness(of picture: CGImage) -> CGFloat {
        var pixel: [UInt8] = [0, 0, 0, 0]
        pixel.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            context.interpolationQuality = .medium
            context.draw(picture, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return (0.2126 * CGFloat(pixel[0]) + 0.7152 * CGFloat(pixel[1]) + 0.0722 * CGFloat(pixel[2])) / 255
    }

    private static func draw(aspect: CGFloat, width: CGFloat, _ body: (CGContext, CGSize) -> Void) -> CGImage? {
        let size = CGSize(width: width.rounded(), height: (width / max(aspect, 0.5)).rounded())
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        context.setFillColor(night(1))
        context.fill(CGRect(origin: .zero, size: size))
        body(context, size)
        return context.makeImage()
    }

    /// The night laid over the picture along a line, `stops`: where, and how much of it.
    private static func fade(_ context: CGContext, from: CGPoint, to: CGPoint, _ stops: [(CGFloat, CGFloat)]) {
        guard let gradient = CGGradient(colorsSpace: space, colors: stops.map { night($0.1) } as CFArray, locations: stops.map(\.0)) else { return }
        context.drawLinearGradient(gradient, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

/// Makes and keeps those pictures, off the main thread.
actor ConsoleArtStore {
    static let shared = ConsoleArtStore()

    private final class Box: NSObject {
        let picture: CGImage
        init(_ picture: CGImage) { self.picture = picture }
    }

    private let memory = NSCache<NSString, Box>()
    private var making: [String: Task<CGImage?, Never>] = [:]

    init() {
        memory.totalCostLimit = 96 * 1024 * 1024  // eleven of Home's at 1080p
    }

    func picture(for game: Game, place: ConsoleArt.Place, size: CGSize) async -> CGImage? {
        guard size.width > 100, size.height > 100 else { return nil }
        let aspect = size.width / size.height
        let key = "\(game.gameID.key) \(place.rawValue) \(Int((aspect * 100).rounded()))"
        if let kept = memory.object(forKey: key as NSString) { return kept.picture }
        if let running = making[key] { return await running.value }
        let task = Task<CGImage?, Never>.detached(priority: .userInitiated) { await Self.make(game, place: place, aspect: aspect) }
        making[key] = task
        let picture = await task.value
        making[key] = nil
        if let picture { memory.setObject(Box(picture), forKey: key as NSString, cost: picture.bytesPerRow * picture.height) }
        return picture
    }

    private static func make(_ game: Game, place: ConsoleArt.Place, aspect: CGFloat) async -> CGImage? {
        if place == .home, let hero = await ArtworkStore.shared.image(for: game, kind: .hero)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
           let picture = ConsoleArt.home(hero, aspect: aspect) {
            return picture
        }
        guard let soft = await ArtworkStore.shared.stageBackdrop(for: game)?.image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        return ConsoleArt.whole(soft, aspect: aspect, place: place)
    }
}

/// The game's picture behind Home and the library in console mode. It follows the selection once that rests for a moment,
/// so going quickly through the covers doesn't fade a picture for each. The new one is ready before the old one goes and
/// fades in over it, which stays whole until then; a game without a picture fades to the night. Never more than these two:
/// a game chosen while one still fades in waits for it.
struct ConsoleBackdrop: View {
    let game: Game?
    let place: ConsoleArt.Place
    let metrics: ConsoleMetrics
    @Environment(\.consoleArrived) private var arrived
    @Environment(\.reduceMotion) private var reduceMotion
    /// Over the night, the bottom first: what stands, and while the next one fades in, that one over it.
    @State private var layers: [Shown] = []
    /// How many there have been, to tell them apart.
    @State private var count = 0

    /// A picture, or the night for a game without one.
    private struct Shown: Identifiable {
        /// The game, page and shape it's made for: the same doesn't fade in again.
        let key: String
        let picture: CGImage?
        /// How long it takes to come, in seconds.
        let fade: Double
        let id: Int
    }

    private struct Wanted: Equatable {
        let game: String?
        let place: ConsoleArt.Place
        let size: CGSize
    }

    var body: some View {
        // What comes fades itself in; what it covers is taken out afterwards, outside any animation. Taken out inside one,
        // SwiftUI drew the old picture behind the night, so it was gone from one frame to the next (29.12.2026), or kept
        // it as a third while the next one came.
        ZStack {
            Theme.night
            ForEach(layers) { shown in
                FadeIn(duration: shown.fade) {
                    if let picture = shown.picture {
                        Image(decorative: picture, scale: 1).resizable().scaledToFill()
                    } else {
                        Theme.night
                    }
                } done: {
                    // All in: what's under it is out of sight and goes. A night that has come goes too, it's there anyway.
                    layers.removeAll { $0.id < shown.id || $0.id == shown.id && shown.picture == nil }
                }
            }
        }
        .scaleEffect(arrived || reduceMotion ? 1 : 1.03)
        .animation(arrived ? .timingCurve(0.16, 1, 0.3, 1, duration: 0.7) : nil, value: arrived)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: Wanted(game: game?.id, place: place, size: metrics.size)) {
            if !layers.isEmpty { try? await Task.sleep(for: .milliseconds(140)) }
            guard !Task.isCancelled else { return }
            let size = metrics.size
            var picture: CGImage?
            if let game { picture = await ConsoleArtStore.shared.picture(for: game, place: place, size: size) }
            guard !Task.isCancelled else { return }
            // The curtain of this game's start stands on the same picture, also while the fade waits.
            GameBackdrop.pageScene = game.flatMap { game in picture.map { GameBackdrop.Scene(game: game.name, picture: $0) } }
            // While one still comes in over another, the next waits: what's under may not go before that one is all in.
            // Not for good: a Mac that draws nothing (display asleep) may never say so.
            let latest = ContinuousClock.now + .seconds(1)
            while layers.count > 1, ContinuousClock.now < latest {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled else { return }
            }
            // A game without any picture stands before the plain night, never before the last game's.
            let shape = "\(place.rawValue) \(Int((size.width / max(size.height, 1) * 100).rounded()))"
            show(picture, key: picture == nil ? "night" : "\(game?.id ?? "") \(shape)")
        }
    }

    private func show(_ picture: CGImage?, key: String) {
        guard key != layers.last?.key, picture != nil || !layers.isEmpty else { return }
        count += 1
        layers = layers.suffix(1) + [Shown(key: key, picture: picture, fade: layers.isEmpty ? 0.2 : 0.35, id: count)]
    }
}

/// Fades its content in once, as it comes, and says when it's all in.
private struct FadeIn<Content: View>: View {
    let duration: Double
    @ViewBuilder let content: Content
    let done: () -> Void
    @State private var isIn = false

    var body: some View {
        content.opacity(isIn ? 1 : 0).onAppear {
            withAnimation(.easeInOut(duration: duration)) { isIn = true } completion: { done() }
        }
    }
}
